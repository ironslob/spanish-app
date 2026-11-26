import Foundation
import LearningCore
import XCTest

@testable import VocabularyApp

final class TestClock: LearningClock, @unchecked Sendable {
    private let lock = NSLock()
    private var current: Date

    init(_ start: Date) { current = start }

    func now() -> Date {
        lock.lock()
        defer { lock.unlock() }
        return current
    }

    func advance(_ seconds: TimeInterval) {
        lock.lock()
        current = current.addingTimeInterval(seconds)
        lock.unlock()
    }
}

let startInstant: Date = ISO8601DateFormatter().date(from: "2027-01-04T09:00:00Z")!

/// A real SwiftData store in a unique temporary directory, plus a service wired to it.
struct Harness {
    let directory: URL
    let storeURL: URL
    let store: SwiftDataLearningStore
    let clock: TestClock
    let service: LearningService
    let catalog: ContentCatalog

    static func make(
        directory: URL? = nil,
        clock: TestClock = TestClock(startInstant),
        catalog: ContentCatalog? = nil,
        onboarded: Bool = true
    ) async throws -> Harness {
        let directory =
            directory
            ?? FileManager.default.temporaryDirectory
            .appendingPathComponent("integration-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("learning.store")
        let store = try await StoreFactory.openStore(at: url, isTemporary: true)
        let content = try catalog ?? ContentService.bundled().load().catalog
        let service = LearningService(
            store: store, catalog: content, clock: clock, calendarProvider: .fixed("UTC"), ids: RandomIDs()
        )
        let harness = Harness(
            directory: directory, storeURL: url, store: store, clock: clock, service: service,
            catalog: content
        )
        if onboarded { try await service.chooseBeginner() }
        return harness
    }

    /// Opens the same store file again with a new container, store and service (a relaunch).
    func relaunch() async throws -> Harness {
        try await Harness.make(directory: directory, clock: clock, catalog: catalog, onboarded: false)
    }

    func snapshot() async throws -> LearningSnapshot {
        try await store.loadSnapshot(catalog: catalog)
    }

    /// Shows, reveals and rates the current card. Returns the presentation ID.
    @discardableResult
    func rateCurrent(_ rating: Rating, reveal: Bool = true) async throws -> UUID {
        guard case .card(let card) = try await service.currentStep() else {
            throw XCTSkip("session already finished")
        }
        if reveal && rating != .alreadyKnow {
            _ = try await service.reveal(presentationID: card.presentationID)
        }
        _ = try await service.submitRating(presentationID: card.presentationID, rating: rating)
        return card.presentationID
    }
}

extension XCTestCase {
    func makeHarness(
        catalog: ContentCatalog? = nil, onboarded: Bool = true, clock: TestClock = TestClock(startInstant)
    ) async throws -> Harness {
        let harness = try await Harness.make(clock: clock, catalog: catalog, onboarded: onboarded)
        addTeardownBlock { try? FileManager.default.removeItem(at: harness.directory) }
        return harness
    }
}
