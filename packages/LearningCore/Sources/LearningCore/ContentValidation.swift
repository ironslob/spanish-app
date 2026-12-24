import Foundation

public enum IssueSeverity: String, Sendable, Equatable {
    case error
    case warning
}

public struct ContentIssue: Sendable, Equatable, CustomStringConvertible {
    public var severity: IssueSeverity
    /// nil for manifest-level and collection-level issues.
    public var entryID: String?
    public var message: String

    public var description: String {
        let prefix = severity == .error ? "error" : "warning"
        if let entryID { return "\(prefix): [\(entryID)] \(message)" }
        return "\(prefix): \(message)"
    }
}

public enum ReviewStatus: String, Codable, Sendable {
    case pending
    case approved
    case changesRequested
}

/// One line of `content/review/review-log.json`. Kept apart from the entry contract.
public struct ReviewRecord: Codable, Sendable, Equatable {
    public var entryID: String
    public var contentVersion: Int
    public var status: ReviewStatus
    public var reviewer: String?
    public var reviewedAt: String?
    public var notes: String?

    public init(
        entryID: String,
        contentVersion: Int,
        status: ReviewStatus,
        reviewer: String? = nil,
        reviewedAt: String? = nil,
        notes: String? = nil
    ) {
        self.entryID = entryID
        self.contentVersion = contentVersion
        self.status = status
        self.reviewer = reviewer
        self.reviewedAt = reviewedAt
        self.notes = notes
    }
}

public enum ValidationProfile: String, Sendable {
    /// At least 20 active verb and noun entries per band. Phrases are additional (ADR 0013).
    case prototype
    /// At least 200 active verb and noun entries per band, every active entry approved by a named reviewer.
    case release

    /// The 20 / 200 thresholds count verbs and nouns. Phrases do not fill this quota.
    public var minimumWordEntriesPerBand: Int { self == .prototype ? 20 : 200 }
}

public struct ContentValidationReport: Sendable, Equatable {
    public var issues: [ContentIssue]
    /// Entries with at least one error. These are excluded from the catalogue.
    public var invalidEntryIDs: Set<String>
    /// Problems that make the whole manifest unusable (blocks content; never touches stored progress).
    public var manifestErrors: [ContentError]
    public var activeCountByBand: [Int: Int]
    /// Active verbs and nouns per band. Profile thresholds use this count, not phrases.
    public var activeWordCountByBand: [Int: Int]

    public var errors: [ContentIssue] { issues.filter { $0.severity == .error } }
    public var warnings: [ContentIssue] { issues.filter { $0.severity == .warning } }
    public var isValid: Bool { errors.isEmpty && manifestErrors.isEmpty }
}

public enum ContentValidator {
    public static let allowedPartsOfSpeech: Set<String> = ["verb", "noun", "phrase"]
    /// Phrases are capped at one third of each band's active entries (ADR 0013); enforced by the release profile.
    public static let phraseMixDenominator = 3
    private static let articles: [String] = ["el ", "la ", "los ", "las ", "un ", "una ", "unos ", "unas "]

    /// Normalised phrase text for duplicate detection (ADR 0013): lowercased, punctuation removed, whitespace collapsed.
    public static func normalisedPhrase(_ text: String) -> String {
        let stripped = text.lowercased().filter { !"¿?¡!.,;:".contains($0) }
        return stripped.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// Validates entries and manifest. `knownIDs`, `reviews` and `profile` are optional: the app loader omits
    /// them (structural checks only), while `validate-content` supplies them.
    public static func validate(
        entries: [VocabularyEntry],
        manifest: VocabularyManifest,
        knownIDs: Set<String>? = nil,
        reviews: [ReviewRecord]? = nil,
        profile: ValidationProfile? = nil
    ) -> ContentValidationReport {
        var issues: [ContentIssue] = []
        var invalid: Set<String> = []
        var manifestErrors: [ContentError] = []

        func entryError(_ entry: VocabularyEntry, _ message: String) {
            issues.append(ContentIssue(severity: .error, entryID: entry.id, message: message))
            invalid.insert(entry.id)
        }
        func entryWarning(_ entry: VocabularyEntry, _ message: String) {
            issues.append(ContentIssue(severity: .warning, entryID: entry.id, message: message))
        }
        func collectionError(_ message: String) {
            issues.append(ContentIssue(severity: .error, entryID: nil, message: message))
        }

        // Manifest
        if manifest.schemaVersion != VocabularyManifest.supportedSchemaVersion {
            manifestErrors.append(.unsupportedSchemaVersion(manifest.schemaVersion))
            collectionError("Unsupported schema version \(manifest.schemaVersion).")
        }
        if manifest.entryCount != entries.count {
            manifestErrors.append(.entryCountMismatch(declared: manifest.entryCount, actual: entries.count))
            collectionError(
                "Manifest entryCount \(manifest.entryCount) does not match \(entries.count) entries.")
        }

        // Duplicate IDs: every copy is excluded.
        var seen: [String: Int] = [:]
        for entry in entries { seen[entry.id, default: 0] += 1 }
        for (id, count) in seen where count > 1 {
            issues.append(
                ContentIssue(severity: .error, entryID: id, message: "Duplicate ID (\(count) entries)."))
            invalid.insert(id)
        }

        func blank(_ value: String) -> Bool { value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

        for entry in entries {
            if blank(entry.id) { entryError(entry, "Missing id.") }
            if entry.id.contains(where: \.isWhitespace) {
                entryError(entry, "ID must not contain whitespace.")
            }
            if entry.id.lowercased() == entry.lemma.lowercased()
                || entry.id.lowercased() == entry.displaySpanish.lowercased()
            {
                entryError(entry, "ID must not be the displayed Spanish term.")
            }
            if blank(entry.lemma) { entryError(entry, "Missing lemma.") }
            if blank(entry.displaySpanish) { entryError(entry, "Missing displaySpanish.") }
            if !allowedPartsOfSpeech.contains(entry.partOfSpeech) {
                entryError(
                    entry,
                    "Part of speech '\(entry.partOfSpeech)' is not allowed; use verb, noun or phrase (ADR 0003, ADR 0013)."
                )
            }
            if entry.partOfSpeech == "phrase", !entry.id.hasPrefix("ph-") {
                entryError(entry, "Phrase IDs must start with 'ph-' (ADR 0013).")
            }
            if entry.partOfSpeech != "phrase", entry.id.hasPrefix("ph-") {
                entryError(entry, "Only phrases may use the 'ph-' ID prefix (ADR 0013).")
            }
            if blank(entry.englishPrimary) { entryError(entry, "Missing primary English meaning.") }
            if entry.englishAlternatives.contains(where: blank) {
                entryError(entry, "Blank alternative translation.")
            }
            if blank(entry.exampleSpanish) { entryError(entry, "Missing Spanish example.") }
            if blank(entry.exampleEnglish) { entryError(entry, "Missing English example translation.") }
            if let context = entry.frontContext, blank(context) { entryError(entry, "Blank frontContext.") }
            if let note = entry.regionalNote, blank(note) { entryError(entry, "Blank regionalNote.") }
            if !(LearningRules.minBand...LearningRules.maxBand).contains(entry.band) {
                entryError(
                    entry, "Band \(entry.band) is outside \(LearningRules.minBand)–\(LearningRules.maxBand).")
            }
            if entry.usefulnessRank < 1 { entryError(entry, "Usefulness rank must be 1 or more.") }
            if blank(entry.provenance) { entryError(entry, "Missing provenance.") }
            if blank(entry.licence) { entryError(entry, "Missing licence.") }
            if entry.contentVersion < 1 || entry.contentVersion > manifest.contentVersion {
                entryError(
                    entry,
                    "contentVersion \(entry.contentVersion) must be between 1 and the manifest's \(manifest.contentVersion)."
                )
            }
            if entry.partOfSpeech == "noun",
                !articles.contains(where: { entry.displaySpanish.lowercased().hasPrefix($0) })
            {
                entryWarning(entry, "Noun display form normally includes its article.")
            }
            // The English answer must never leak into front content.
            if let context = entry.frontContext,
                context.lowercased().contains(entry.englishPrimary.lowercased()), !blank(entry.englishPrimary)
            {
                entryError(entry, "frontContext must not contain the English answer.")
            }
        }

        let active = entries.filter { !$0.isRetired && !invalid.contains($0.id) }

        // Ranks are unique within a band among active entries.
        var ranks: [String: [String]] = [:]
        for entry in active { ranks["\(entry.band)#\(entry.usefulnessRank)", default: []].append(entry.id) }
        for (key, ids) in ranks where ids.count > 1 {
            for id in ids {
                issues.append(
                    ContentIssue(
                        severity: .error, entryID: id,
                        message: "Usefulness rank \(key) is not unique within its band."))
                invalid.insert(id)
            }
        }

        // Phrases: normalised text must be unique among active phrases (ADR 0013). The lemma rule below does not apply to them (ADR 0014).
        var phraseTexts: [String: [String]] = [:]
        for entry in active where entry.partOfSpeech == "phrase" {
            phraseTexts[normalisedPhrase(entry.displaySpanish), default: []].append(entry.id)
        }
        for (_, ids) in phraseTexts where ids.count > 1 {
            for id in ids {
                issues.append(
                    ContentIssue(
                        severity: .error, entryID: id,
                        message: "Phrase text repeats another phrase (ADR 0013)."))
                invalid.insert(id)
            }
        }

        // A lemma and part of speech may repeat only with a distinct frontContext.
        var lemmaKeys: [String: [VocabularyEntry]] = [:]
        for entry in active where entry.partOfSpeech != "phrase" {
            lemmaKeys["\(entry.lemma.lowercased())#\(entry.partOfSpeech)", default: []].append(entry)
        }
        for (_, group) in lemmaKeys where group.count > 1 {
            let contexts = group.map { ($0.frontContext ?? "").lowercased() }
            if Set(contexts).count != group.count || contexts.contains("") {
                for entry in group {
                    entryError(entry, "Lemma and part of speech repeat without a distinct frontContext.")
                }
            }
        }

        // Calibration IDs: four per band for bands 1–3, existing, active and in the right band.
        var calibrationProblems: [String] = []
        let byID = Dictionary(entries.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var allCalibration: [String] = []
        for band in LearningRules.minBand...LearningRules.maxBand {
            let ids = manifest.calibrationIDsByBand[String(band)] ?? []
            allCalibration += ids
            if ids.count != LearningRules.calibrationCardsPerBand {
                calibrationProblems.append(
                    "band \(band) needs \(LearningRules.calibrationCardsPerBand) IDs, has \(ids.count)")
            }
            for id in ids {
                guard let entry = byID[id] else {
                    calibrationProblems.append("\(id) does not exist")
                    continue
                }
                if entry.isRetired { calibrationProblems.append("\(id) is retired") }
                if invalid.contains(id) { calibrationProblems.append("\(id) is invalid") }
                if entry.band != band {
                    calibrationProblems.append("\(id) is band \(entry.band), listed under band \(band)")
                }
                if entry.partOfSpeech == "phrase" {
                    calibrationProblems.append(
                        "\(id) is a phrase; calibration cards are verbs and nouns (ADR 0013)")
                }
            }
        }
        if Set(allCalibration).count != allCalibration.count {
            calibrationProblems.append("duplicate calibration IDs")
        }
        if !calibrationProblems.isEmpty {
            manifestErrors.append(.invalidCalibration(calibrationProblems))
            for problem in calibrationProblems { collectionError("Calibration: \(problem).") }
        }

        // Known IDs may never be deleted; retirement is the only removal.
        if let knownIDs {
            for id in knownIDs.sorted() where byID[id] == nil {
                collectionError("Known ID \(id) was deleted. Retire it instead.")
            }
        }

        // Profile thresholds and review state.
        var activeCounts: [Int: Int] = [:]
        var wordCounts: [Int: Int] = [:]
        for entry in entries where !entry.isRetired && !invalid.contains(entry.id) {
            activeCounts[entry.band, default: 0] += 1
            if entry.partOfSpeech == "verb" || entry.partOfSpeech == "noun" {
                wordCounts[entry.band, default: 0] += 1
            }
        }
        if let profile {
            for band in LearningRules.minBand...LearningRules.maxBand
            where (wordCounts[band] ?? 0) < profile.minimumWordEntriesPerBand {
                collectionError(
                    "Band \(band) has \(wordCounts[band] ?? 0) active verb and noun entries; the \(profile.rawValue) profile needs at least \(profile.minimumWordEntriesPerBand)."
                )
            }
            if profile == .release {
                // Mix limit (ADR 0013): phrases may be at most one third of each band's active entries.
                var phraseCounts: [Int: Int] = [:]
                for entry in entries
                where !entry.isRetired && !invalid.contains(entry.id) && entry.partOfSpeech == "phrase" {
                    phraseCounts[entry.band, default: 0] += 1
                }
                for band in LearningRules.minBand...LearningRules.maxBand {
                    let phrases = phraseCounts[band] ?? 0
                    let total = activeCounts[band] ?? 0
                    if phrases * phraseMixDenominator > total {
                        collectionError(
                            "Band \(band) has \(phrases) phrases of \(total) active entries; phrases may be at most one third (ADR 0013)."
                        )
                    }
                }
                let reviewByID = Dictionary(
                    (reviews ?? []).map { ($0.entryID, $0) }, uniquingKeysWith: { _, last in last })
                for entry in entries where !entry.isRetired {
                    let lowered = entry.licence.lowercased()
                    if lowered.contains("todo") || lowered.contains("placeholder") || lowered.contains("<") {
                        issues.append(
                            ContentIssue(
                                severity: .error, entryID: entry.id, message: "Licence is a placeholder."))
                    }
                    guard let record = reviewByID[entry.id], record.status == .approved,
                        let reviewer = record.reviewer, !blank(reviewer),
                        record.contentVersion >= entry.contentVersion
                    else {
                        issues.append(
                            ContentIssue(
                                severity: .error, entryID: entry.id,
                                message: "Not approved by a named reviewer."))
                        continue
                    }
                }
            }
        }

        return ContentValidationReport(
            issues: issues,
            invalidEntryIDs: invalid,
            manifestErrors: manifestErrors,
            activeCountByBand: activeCounts,
            activeWordCountByBand: wordCounts
        )
    }
}

/// Decodes bundled JSON and builds the catalogue. Manifest-level problems throw; entry-level problems
/// exclude just those entries and are reported.
public enum ContentLoader {
    public struct Loaded: Sendable, Equatable {
        public var catalog: ContentCatalog
        public var report: ContentValidationReport
    }

    public static func load(manifestData: Data, entriesData: Data) throws -> Loaded {
        let decoder = JSONDecoder()
        let manifest: VocabularyManifest
        do {
            manifest = try decoder.decode(VocabularyManifest.self, from: manifestData)
        } catch {
            throw ContentError.undecodableManifest(String(describing: error))
        }
        guard manifest.schemaVersion == VocabularyManifest.supportedSchemaVersion else {
            throw ContentError.unsupportedSchemaVersion(manifest.schemaVersion)
        }
        let entries: [VocabularyEntry]
        do {
            entries = try decoder.decode([VocabularyEntry].self, from: entriesData)
        } catch {
            throw ContentError.undecodableEntries(String(describing: error))
        }
        let report = ContentValidator.validate(entries: entries, manifest: manifest)
        if let first = report.manifestErrors.first { throw first }
        let usable = entries.filter { !report.invalidEntryIDs.contains($0.id) }
        guard !usable.isEmpty else { throw ContentError.noUsableEntries }
        return Loaded(catalog: ContentCatalog(manifest: manifest, entries: usable), report: report)
    }
}
