import Foundation

/// One vocabulary sense (architecture.md §2). Never use a displayed Spanish term as an identifier.
public struct VocabularyEntry: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var lemma: String
    public var displaySpanish: String
    public var partOfSpeech: String
    public var frontContext: String?
    public var englishPrimary: String
    public var englishAlternatives: [String]
    public var exampleSpanish: String
    public var exampleEnglish: String
    public var regionalNote: String?
    public var band: Int
    public var usefulnessRank: Int
    public var provenance: String
    public var licence: String
    public var contentVersion: Int
    public var isRetired: Bool

    public init(
        id: String,
        lemma: String,
        displaySpanish: String,
        partOfSpeech: String,
        frontContext: String? = nil,
        englishPrimary: String,
        englishAlternatives: [String] = [],
        exampleSpanish: String,
        exampleEnglish: String,
        regionalNote: String? = nil,
        band: Int,
        usefulnessRank: Int,
        provenance: String,
        licence: String,
        contentVersion: Int,
        isRetired: Bool = false
    ) {
        self.id = id
        self.lemma = lemma
        self.displaySpanish = displaySpanish
        self.partOfSpeech = partOfSpeech
        self.frontContext = frontContext
        self.englishPrimary = englishPrimary
        self.englishAlternatives = englishAlternatives
        self.exampleSpanish = exampleSpanish
        self.exampleEnglish = exampleEnglish
        self.regionalNote = regionalNote
        self.band = band
        self.usefulnessRank = usefulnessRank
        self.provenance = provenance
        self.licence = licence
        self.contentVersion = contentVersion
        self.isRetired = isRetired
    }
}

public struct VocabularyManifest: Codable, Sendable, Equatable {
    public static let supportedSchemaVersion = 1

    public var schemaVersion: Int
    public var contentVersion: Int
    public var entryCount: Int
    /// Keys "1", "2", "3"; four IDs each, ordered from easier to harder.
    public var calibrationIDsByBand: [String: [String]]

    public init(
        schemaVersion: Int,
        contentVersion: Int,
        entryCount: Int,
        calibrationIDsByBand: [String: [String]]
    ) {
        self.schemaVersion = schemaVersion
        self.contentVersion = contentVersion
        self.entryCount = entryCount
        self.calibrationIDsByBand = calibrationIDsByBand
    }

    /// Calibration IDs ordered band 1, 2, 3 and, within a band, in manifest order.
    public var orderedCalibrationIDs: [String] {
        (LearningRules.minBand...LearningRules.maxBand).flatMap { calibrationIDsByBand[String($0)] ?? [] }
    }
}

/// Immutable view of the bundled vocabulary used by every selection function.
public struct ContentCatalog: Sendable, Equatable {
    public let manifest: VocabularyManifest
    public let entriesByID: [String: VocabularyEntry]

    public init(manifest: VocabularyManifest, entries: [VocabularyEntry]) {
        self.manifest = manifest
        var byID: [String: VocabularyEntry] = [:]
        for entry in entries { byID[entry.id] = entry }
        self.entriesByID = byID
    }

    public func entry(_ id: String) -> VocabularyEntry? { entriesByID[id] }

    /// Present and not retired.
    public func isActive(_ id: String) -> Bool {
        guard let entry = entriesByID[id] else { return false }
        return !entry.isRetired
    }

    public var activeEntries: [VocabularyEntry] {
        entriesByID.values.filter { !$0.isRetired }
            .sorted { ($0.band, $0.usefulnessRank, $0.id) < ($1.band, $1.usefulnessRank, $1.id) }
    }
}
