import Foundation
import LearningCore
import OSLog

/// What the app needs at runtime, or the reason it can't run. Composition happens here and only here.
struct AppEnvironment: Sendable {
    let service: LearningService
    let excludedEntryCount: Int
}

enum LaunchProblem: Error, Equatable {
    case content(String)
    case store(String)

    var title: String {
        switch self {
        case .content: return "The vocabulary can't be loaded"
        case .store: return "Your progress can't be opened"
        }
    }

    var message: String {
        switch self {
        case .content(let detail):
            return "\(detail)\n\nYour saved progress hasn't been changed."
        case .store(let detail):
            return
                "\(detail)\n\nYour saved progress hasn't been moved or deleted. Restart the app, and if this keeps happening restore from a backup."
        }
    }
}

enum AppComposition {
    private static let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "app", category: "launch")

    static func make(arguments: [String] = CommandLine.arguments) async -> Result<
        AppEnvironment, LaunchProblem
    > {
        // Content first: invalid content blocks learning but never touches stored progress.
        let content: ContentService.Result
        do {
            content = try ContentService.bundled().load()
        } catch {
            log.error("Content failed to load")
            return .failure(.content(String(describing: error)))
        }
        if !content.excludedEntryIDs.isEmpty {
            log.error("Excluded \(content.excludedEntryIDs.count) invalid vocabulary entries")
        }

        var clock: any LearningClock = SystemClock()
        var calendar = CalendarProvider.system
        var storeURL: URL
        var isTemporary = false
        do {
            storeURL = try StoreFactory.defaultStoreURL(
                bundleIdentifier: Bundle.main.bundleIdentifier ?? "app")
        } catch {
            return .failure(.store("The storage location is unavailable."))
        }

        #if DEBUG
            let options = TestHooks(arguments: arguments)
            if let now = options.now { clock = OffsetClock(start: now) }
            if let zone = options.timeZone { calendar = .fixed(zone) }
            if let url = options.storeURL {
                storeURL = url
                isTemporary = true
            }
        #endif

        let store: SwiftDataLearningStore
        do {
            store = try await StoreFactory.openStore(at: storeURL, isTemporary: isTemporary)
        } catch {
            log.error("Store failed to open")
            return .failure(.store(String(describing: error)))
        }

        #if DEBUG
            if options.failNextSave { store.faults.failNext() }
            if let fixture = options.fixture {
                do {
                    try await FixtureSeeder.seed(
                        fixture, into: store, catalog: content.catalog, now: clock.now(),
                        calendar: calendar.calendar())
                } catch {
                    return .failure(.store("Fixture '\(fixture)' was refused: \(error)"))
                }
            }
        #endif

        let service = LearningService(
            store: store, catalog: content.catalog, clock: clock, calendarProvider: calendar)
        return .success(AppEnvironment(service: service, excludedEntryCount: content.excludedEntryIDs.count))
    }
}
