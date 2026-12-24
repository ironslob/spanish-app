import LearningCore
import SwiftData
import XCTest

@testable import VocabularyApp

final class PersistenceTests: XCTestCase {
    func testEveryRecordRoundTripsAndSurvivesReopening() async throws {
        let first = try await makeHarness()
        try await XCTUnwrapAsync(await first.service.startPractice())
        try await first.rateCurrent(.knewIt)
        try await first.rateCurrent(.forgot)
        _ = try await first.service.currentStep()  // leaves an unanswered card in the stored session

        let before = try await first.snapshot()
        let sessionBefore = try await first.store.loadActiveSession()
        XCTAssertEqual(before.events.count, 2)
        XCTAssertEqual(before.states.count, 2)
        XCTAssertEqual(before.allowances.count, 1)
        XCTAssertTrue(before.settings.onboardingComplete)
        XCTAssertNotNil(sessionBefore?.currentPresentationID)

        let second = try await first.relaunch()
        let after = try await second.snapshot()
        XCTAssertEqual(
            after.events.sorted(by: ReviewEvent.isOrderedBefore),
            before.events.sorted(by: ReviewEvent.isOrderedBefore))
        XCTAssertEqual(after.states, before.states)
        XCTAssertEqual(after.allowances, before.allowances)
        XCTAssertEqual(after.settings, before.settings)
        let sessionAfter = try await second.store.loadActiveSession()
        XCTAssertEqual(sessionAfter, sessionBefore)
    }

    func testCorruptStoreFileThrowsATypedErrorAndIsLeftUnchanged() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
            "corrupt-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("learning.store")
        let garbage = Data((0..<8192).map { UInt8(truncatingIfNeeded: $0 &* 31 &+ 7) })
        try garbage.write(to: url)

        XCTAssertThrowsError(try StoreFactory.openContainer(at: url)) { error in
            guard case PersistenceError.storeOpenFailed = error else {
                return XCTFail("expected storeOpenFailed, got \(error)")
            }
        }
        XCTAssertEqual(
            try Data(contentsOf: url), garbage, "the unreadable store must be left byte-for-byte unchanged")
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
    }

    func testFixturesAreRefusedUnlessTheStoreIsTemporary() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
            "real-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
        let store = try await StoreFactory.openStore(
            at: directory.appendingPathComponent("learning.store"), isTemporary: false)
        do {
            try await store.seed(
                states: [], allowances: [], settings: LearnerSettings(onboardingComplete: true))
            XCTFail("seeding a non-temporary store must be refused")
        } catch {
            XCTAssertEqual(error as? PersistenceError, .fixtureRefused)
        }
    }

    func testResetAllClearsARealStoreAndLeavesFixtureSeedingRefused() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
            "reset-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("learning.store")
        let store = try await StoreFactory.openStore(at: url, isTemporary: false)
        let catalog = try ContentService.bundled().load().catalog
        let service = LearningService(
            store: store, catalog: catalog, clock: TestClock(startInstant), calendarProvider: .fixed("UTC"),
            ids: RandomIDs())
        try await service.chooseBeginner()
        try await service.startPractice()
        guard case .card(let card) = try await service.currentStep() else { return XCTFail("no card") }
        _ = try await service.reveal(presentationID: card.presentationID)
        _ = try await service.submitRating(presentationID: card.presentationID, rating: .knewIt)

        let before = try await store.loadSnapshot(catalog: catalog)
        XCTAssertEqual(before.events.count, 1)
        XCTAssertEqual(before.states.count, 1)
        XCTAssertEqual(before.allowances.count, 1)
        XCTAssertTrue(before.settings.onboardingComplete)
        let activeBefore = try await store.loadActiveSession()
        XCTAssertNotNil(activeBefore)

        try await store.resetAll()
        let cleared = try await store.loadSnapshot(catalog: catalog)
        XCTAssertTrue(cleared.events.isEmpty)
        XCTAssertTrue(cleared.states.isEmpty)
        XCTAssertTrue(cleared.allowances.isEmpty)
        XCTAssertEqual(cleared.settings, LearnerSettings())
        let activeAfter = try await store.loadActiveSession()
        XCTAssertNil(activeAfter)
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path), "the store file stays in place")

        let reopened = try await StoreFactory.openStore(at: url, isTemporary: false)
        let afterRelaunch = try await reopened.loadSnapshot(catalog: catalog)
        XCTAssertTrue(afterRelaunch.events.isEmpty)
        XCTAssertEqual(afterRelaunch.settings, LearnerSettings())

        do {
            try await reopened.seed(
                states: [], allowances: [], settings: LearnerSettings(onboardingComplete: true))
            XCTFail("seeding a non-temporary store must stay refused")
        } catch {
            XCTAssertEqual(error as? PersistenceError, .fixtureRefused)
        }
    }

    func testStoreLocationIsSeparatedByBundleIdentifier() throws {
        let debug = try StoreFactory.defaultStoreURL(bundleIdentifier: "test.bundle.dev")
        let release = try StoreFactory.defaultStoreURL(bundleIdentifier: "test.bundle")
        XCTAssertNotEqual(debug.deletingLastPathComponent(), release.deletingLastPathComponent())
        try? FileManager.default.removeItem(at: debug.deletingLastPathComponent())
        try? FileManager.default.removeItem(at: release.deletingLastPathComponent())
    }
}

/// Unwraps nothing; asserts an async expression doesn't throw. Keeps test bodies linear.
func XCTUnwrapAsync<T>(
    _ expression: @autoclosure () async throws -> T, file: StaticString = #filePath, line: UInt = #line
) async throws {
    _ = try await expression()
}
