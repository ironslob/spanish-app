import LearningCore
import XCTest

@testable import VocabularyApp

final class ContentServiceTests: XCTestCase {
    func testBundledContentLoadsSevenHundredAndTwentyEntries() throws {
        let result = try ContentService.bundled().load()
        XCTAssertEqual(result.catalog.activeEntries.count, 720)
        XCTAssertTrue(result.excludedEntryIDs.isEmpty)
        XCTAssertEqual(Set(result.catalog.activeEntries.map(\.partOfSpeech)), ["verb", "noun", "phrase"])
        XCTAssertEqual(result.catalog.manifest.orderedCalibrationIDs.count, 12)
    }

    func testInvalidManifestIsATypedErrorAndLeavesTheStoreUntouched() async throws {
        let harness = try await makeHarness()
        try await harness.service.startPractice()
        try await harness.rateCurrent(.knewIt)
        let before = try await harness.snapshot()

        let good = ContentService.bundled()
        var manifest = try JSONDecoder().decode(VocabularyManifest.self, from: try good.manifestData())
        manifest.schemaVersion = 99
        let brokenManifest = try JSONEncoder().encode(manifest)
        let bad = ContentService(manifestData: { brokenManifest }, entriesData: good.entriesData)
        XCTAssertThrowsError(try bad.load()) { error in
            XCTAssertEqual(error as? ContentError, .unsupportedSchemaVersion(99))
        }
        let after = try await harness.snapshot()
        XCTAssertEqual(after.events, before.events)
        XCTAssertEqual(after.states, before.states)
    }

    func testAnInvalidEntryIsExcludedAndTheOthersRemain() throws {
        let good = ContentService.bundled()
        var entries = try JSONDecoder().decode([VocabularyEntry].self, from: try good.entriesData())
        let broken = entries.first {
            $0.id != "es-0011" && $0.id != "es-0006" && $0.id != "es-0012" && $0.id != "es-0010"
        }!
        let index = entries.firstIndex { $0.id == broken.id }!
        entries[index].englishPrimary = ""
        let brokenEntries = try JSONEncoder().encode(entries)
        let service = ContentService(manifestData: good.manifestData, entriesData: { brokenEntries })
        let result = try service.load()
        XCTAssertEqual(result.excludedEntryIDs, [broken.id])
        XCTAssertEqual(result.catalog.activeEntries.count, 719)
        XCTAssertNil(result.catalog.entry(broken.id))
    }

    func testMalformedEntriesAreATypedError() throws {
        let good = ContentService.bundled()
        let service = ContentService(manifestData: good.manifestData, entriesData: { Data("[{".utf8) })
        XCTAssertThrowsError(try service.load()) { error in
            guard case ContentError.undecodableEntries = error else { return XCTFail("got \(error)") }
        }
    }
}
