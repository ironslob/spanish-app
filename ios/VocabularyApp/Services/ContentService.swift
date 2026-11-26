import Foundation
import LearningCore

/// Loads the bundled vocabulary and validates it with the shared LearningCore validator.
/// Loading never writes to stored progress.
struct ContentService {
    struct Result: Sendable {
        var catalog: ContentCatalog
        /// Entries excluded because they failed validation. Identifiers only, for diagnostics.
        var excludedEntryIDs: [String]
        var warnings: Int
    }

    var manifestData: @Sendable () throws -> Data
    var entriesData: @Sendable () throws -> Data

    init(
        manifestData: @escaping @Sendable () throws -> Data,
        entriesData: @escaping @Sendable () throws -> Data
    ) {
        self.manifestData = manifestData
        self.entriesData = entriesData
    }

    /// Reads `manifest.json` and `entries.json` from a bundle.
    static func bundled(_ bundle: Bundle = .main) -> ContentService {
        @Sendable func read(_ name: String) throws -> Data {
            guard let url = bundle.url(forResource: name, withExtension: "json") else {
                throw ContentError.undecodableManifest("\(name).json is missing from the app bundle.")
            }
            return try Data(contentsOf: url)
        }
        return ContentService(manifestData: { try read("manifest") }, entriesData: { try read("entries") })
    }

    func load() throws -> Result {
        let loaded = try ContentLoader.load(manifestData: try manifestData(), entriesData: try entriesData())
        return Result(
            catalog: loaded.catalog,
            excludedEntryIDs: loaded.report.invalidEntryIDs.sorted(),
            warnings: loaded.report.warnings.count
        )
    }
}
