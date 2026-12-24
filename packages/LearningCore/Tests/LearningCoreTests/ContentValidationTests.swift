import Foundation
import Testing

@testable import LearningCore

@Suite("Content validation")
struct ContentValidationTests {
    private func validate(
        mutating change: (inout [VocabularyEntry]) -> Void = { _ in },
        manifest: ((inout VocabularyManifest) -> Void)? = nil,
        known: Set<String>? = nil,
        reviews: [ReviewRecord]? = nil,
        profile: ValidationProfile? = nil
    ) -> ContentValidationReport {
        var entries = makeCatalog().activeEntries
        var manifestValue = makeCatalog().manifest
        change(&entries)
        manifest?(&manifestValue)
        if manifest == nil { manifestValue.entryCount = entries.count }
        return ContentValidator.validate(
            entries: entries, manifest: manifestValue, knownIDs: known, reviews: reviews, profile: profile)
    }

    private func firstEntryError(_ report: ContentValidationReport, containing text: String) -> Bool {
        report.errors.contains { $0.message.contains(text) }
    }

    @Test("A well-formed catalogue is valid")
    func valid() {
        let report = validate()
        #expect(report.isValid, "\(report.errors)")
        #expect(report.activeCountByBand == [1: 20, 2: 20, 3: 20])
        #expect(report.activeWordCountByBand == [1: 20, 2: 20, 3: 20])
    }

    struct Rule: Sendable, CustomTestStringConvertible {
        var name: String
        var message: String
        var testDescription: String { name }
        var apply: @Sendable (inout [VocabularyEntry]) -> Void
    }

    static let rules: [Rule] = [
        Rule(name: "blank lemma", message: "Missing lemma") { $0[0].lemma = "  " },
        Rule(name: "blank displaySpanish", message: "Missing displaySpanish") { $0[0].displaySpanish = "" },
        Rule(name: "blank English", message: "Missing primary English") { $0[0].englishPrimary = "" },
        Rule(name: "blank alternative", message: "Blank alternative") {
            $0[0].englishAlternatives = ["ok", " "]
        },
        Rule(name: "missing Spanish example", message: "Missing Spanish example") {
            $0[0].exampleSpanish = ""
        },
        Rule(name: "missing English example", message: "Missing English example") {
            $0[0].exampleEnglish = ""
        },
        Rule(name: "blank frontContext", message: "Blank frontContext") { $0[0].frontContext = " " },
        Rule(name: "blank regionalNote", message: "Blank regionalNote") { $0[0].regionalNote = "" },
        Rule(name: "band out of range", message: "outside 1") { $0[0].band = 4 },
        Rule(name: "zero rank", message: "Usefulness rank must be") { $0[0].usefulnessRank = 0 },
        Rule(name: "missing provenance", message: "Missing provenance") { $0[0].provenance = "" },
        Rule(name: "missing licence", message: "Missing licence") { $0[0].licence = "" },
        Rule(name: "content version above the manifest", message: "contentVersion") {
            $0[0].contentVersion = 9
        },
        Rule(name: "content version zero", message: "contentVersion") { $0[0].contentVersion = 0 },
        Rule(name: "disallowed part of speech", message: "not allowed") { $0[0].partOfSpeech = "adjective" },
        Rule(name: "ID with whitespace", message: "whitespace") { $0[0].id = "bad id" },
        Rule(name: "ID equal to the lemma", message: "ID must not be the displayed") {
            $0[0].id = $0[0].lemma
        },
        Rule(name: "English answer leaked into frontContext", message: "must not contain the English answer")
        {
            $0[0].frontContext = "meaning of \($0[0].id) here"
        },
        Rule(name: "duplicate ID", message: "Duplicate ID") { $0[1].id = $0[0].id },
        Rule(name: "duplicate rank in a band", message: "not unique within its band") {
            $0[1].usefulnessRank = $0[0].usefulnessRank
        },
        Rule(name: "repeated lemma without context", message: "repeat without a distinct frontContext") {
            $0[1].lemma = $0[0].lemma
        },
    ]

    @Test("Each rule produces an error and excludes the entry", arguments: rules)
    func ruleViolations(_ rule: Rule) {
        let report = validate { entries in rule.apply(&entries) }
        #expect(
            firstEntryError(report, containing: rule.message),
            "expected '\(rule.message)' in \(report.errors)")
        #expect(!report.isValid)
    }

    @Test("A repeated lemma with distinct front contexts is allowed")
    func repeatedLemmaWithContext() {
        let report = validate { entries in
            entries[1].lemma = entries[0].lemma
            entries[0].frontContext = "in a shop"
            entries[1].frontContext = "in a hotel"
        }
        #expect(report.isValid, "\(report.errors)")
    }

    @Test("A noun without its article is a warning, not an error")
    func nounArticleWarning() {
        let report = validate { entries in
            entries[0].partOfSpeech = "noun"
            entries[0].displaySpanish = "billete"
        }
        #expect(report.isValid)
        #expect(report.warnings.contains { $0.message.contains("article") })
    }

    @Test("Manifest: unsupported schema version and count mismatch")
    func manifestErrors() {
        let schema = validate(manifest: { $0.schemaVersion = 2 })
        #expect(schema.manifestErrors.contains(.unsupportedSchemaVersion(2)))
        let count = validate(manifest: { $0.entryCount += 1 })
        #expect(count.manifestErrors.contains { if case .entryCountMismatch = $0 { true } else { false } })
    }

    @Test("Calibration IDs: wrong count, unknown, retired, wrong band, duplicate")
    func calibrationRules() {
        var report = validate(manifest: { $0.calibrationIDsByBand["1"] = ["e1-01", "e1-02", "e1-03"] })
        #expect(firstEntryError(report, containing: "needs 4 IDs"))
        report = validate(manifest: { $0.calibrationIDsByBand["1"] = ["e1-01", "e1-02", "e1-03", "nope"] })
        #expect(firstEntryError(report, containing: "does not exist"))
        report = validate(manifest: { $0.calibrationIDsByBand["1"] = ["e1-01", "e1-02", "e1-03", "e2-01"] })
        #expect(firstEntryError(report, containing: "listed under band 1"))
        report = validate(manifest: { $0.calibrationIDsByBand["1"] = ["e1-01", "e1-01", "e1-03", "e1-04"] })
        #expect(firstEntryError(report, containing: "duplicate calibration"))
        report = validate(
            mutating: { entries in entries[0].isRetired = true },
            manifest: { _ in }
        )
        #expect(firstEntryError(report, containing: "is retired"))
    }

    @Test("A known ID that disappears is an error; retiring it is fine")
    func knownIDsAreNeverDeleted() {
        let deleted = validate(mutating: { $0.removeAll { $0.id == "e1-10" } }, known: ["e1-10"])
        #expect(firstEntryError(deleted, containing: "Known ID e1-10 was deleted"))
        let retired = validate(
            mutating: { entries in
                if let index = entries.firstIndex(where: { $0.id == "e1-10" }) {
                    entries[index].isRetired = true
                }
            }, known: ["e1-10"])
        #expect(retired.isValid, "\(retired.errors)")
    }

    @Test("Prototype profile needs 20 active verbs and nouns per band; retired entries don't count")
    func prototypeThreshold() {
        let ok = validate(profile: .prototype)
        #expect(ok.isValid)
        let short = validate(
            mutating: { entries in
                if let index = entries.firstIndex(where: { $0.id == "e2-20" }) {
                    entries[index].isRetired = true
                }
            }, profile: .prototype)
        #expect(firstEntryError(short, containing: "Band 2 has 19 active verb and noun entries"))
    }

    @Test("Phrases do not fill the verb-and-noun quota")
    func phrasesDoNotFillWordQuota() {
        let short = validate(
            mutating: { entries in
                if let index = entries.firstIndex(where: { $0.id == "e2-20" }) {
                    entries[index].id = "ph-0099"
                    entries[index].partOfSpeech = "phrase"
                    entries[index].displaySpanish = "Una frase de prueba."
                    entries[index].lemma = "una frase de prueba"
                }
            }, profile: .prototype)
        #expect(firstEntryError(short, containing: "Band 2 has 19 active verb and noun entries"))
        #expect(short.activeCountByBand[2] == 20)
        #expect(short.activeWordCountByBand[2] == 19)
    }

    @Test("Release profile needs 200 verbs and nouns per band, and a named approval for every entry")
    func releaseProfile() {
        let report = validate(profile: .release)
        #expect(firstEntryError(report, containing: "needs at least 200"))
        #expect(firstEntryError(report, containing: "Not approved by a named reviewer"))
    }

    @Test("Release profile accepts only approved, named, current reviews and rejects placeholder licences")
    func releaseReviewRules() {
        let entries = makeCatalog(perBand: 200).activeEntries
        let manifest = makeCatalog(perBand: 200).manifest
        func records(_ status: ReviewStatus = .approved, reviewer: String? = "A. Reviewer", version: Int = 1)
            -> [ReviewRecord]
        {
            entries.map {
                ReviewRecord(entryID: $0.id, contentVersion: version, status: status, reviewer: reviewer)
            }
        }
        #expect(
            ContentValidator.validate(
                entries: entries, manifest: manifest, reviews: records(), profile: .release
            ).isValid)
        #expect(
            !ContentValidator.validate(
                entries: entries, manifest: manifest, reviews: records(.pending), profile: .release
            ).isValid)
        #expect(
            !ContentValidator.validate(
                entries: entries, manifest: manifest, reviews: records(.changesRequested), profile: .release
            ).isValid)
        #expect(
            !ContentValidator.validate(
                entries: entries, manifest: manifest, reviews: records(reviewer: nil), profile: .release
            ).isValid)
        #expect(
            !ContentValidator.validate(
                entries: entries, manifest: manifest, reviews: records(reviewer: " "), profile: .release
            ).isValid)

        var newer = entries
        newer[0].contentVersion = 1
        var newerManifest = manifest
        newerManifest.contentVersion = 2
        newer[0].contentVersion = 2
        #expect(
            !ContentValidator.validate(
                entries: newer, manifest: newerManifest, reviews: records(version: 1), profile: .release
            ).isValid,
            "an approval of an older content version must not cover a changed entry"
        )

        var placeholder = entries
        placeholder[0].licence = "<CONTENT_LICENCE>"
        #expect(
            !ContentValidator.validate(
                entries: placeholder, manifest: manifest, reviews: records(), profile: .release
            ).isValid)
    }

    @Test("Loader: valid data loads; one bad entry is excluded while the rest load")
    func loaderExcludesBadEntries() throws {
        var entries = makeCatalog().activeEntries
        entries[0].englishPrimary = ""
        var manifest = makeCatalog().manifest
        manifest.entryCount = entries.count
        manifest.calibrationIDsByBand["1"] = ["e1-02", "e1-03", "e1-04", "e1-05"]
        let encoder = JSONEncoder()
        let loaded = try ContentLoader.load(
            manifestData: encoder.encode(manifest), entriesData: encoder.encode(entries))
        #expect(loaded.catalog.entry("e1-01") == nil)
        #expect(loaded.catalog.entry("e1-02") != nil)
        #expect(loaded.report.invalidEntryIDs == ["e1-01"])
    }

    @Test("Loader: malformed manifest, bad schema and empty content fail without partial results")
    func loaderManifestFailures() {
        let entries = makeCatalog().activeEntries
        let encoder = JSONEncoder()
        #expect(throws: ContentError.self) {
            try ContentLoader.load(manifestData: Data("{".utf8), entriesData: encoder.encode(entries))
        }
        var bad = makeCatalog().manifest
        bad.schemaVersion = 7
        #expect(throws: ContentError.unsupportedSchemaVersion(7)) {
            try ContentLoader.load(manifestData: encoder.encode(bad), entriesData: encoder.encode(entries))
        }
        #expect(throws: ContentError.self) {
            try ContentLoader.load(
                manifestData: encoder.encode(makeCatalog().manifest), entriesData: Data("[".utf8))
        }
    }
}

@Suite("Local calendar")
struct LocalCalendarTests {
    @Test("Day keys follow local midnight, including across spring-forward and fall-back")
    func dayKeys() {
        // Spring forward in London: 28 March 2027, 01:00 UTC.
        #expect(london.dayKey(for: instant("2027-03-27T23:59:00Z")) == "2027-03-27")
        #expect(london.dayKey(for: instant("2027-03-28T00:30:00Z")) == "2027-03-28")
        // Summer: 23:00 UTC is already the next day in London.
        #expect(london.dayKey(for: instant("2027-06-15T23:00:00Z")) == "2027-06-16")
        // Fall back: 31 October 2027.
        #expect(london.dayKey(for: instant("2027-10-30T23:30:00Z")) == "2027-10-31")
        #expect(london.dayKey(for: instant("2027-10-31T23:30:00Z")) == "2027-10-31")
    }

    @Test("Stored day keys don't change when the device time zone changes")
    func storedKeysAreFixed() {
        let event = makeEvent(
            id: 1, at: instant("2027-07-01T23:30:00Z"), rating: .knewIt, context: .scheduled)
        #expect(event.localDayKey == "2027-07-01")
        #expect(london.dayKey(for: event.reviewedAt) == "2027-07-02")
        #expect(event.localDayKey == "2027-07-01")
    }
}
