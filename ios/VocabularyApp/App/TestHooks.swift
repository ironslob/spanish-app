#if DEBUG
    import Foundation
    import LearningCore

    /// DEBUG-only launch arguments (spec/build-plan.md section 4.10). Compiled out of Release builds.
    ///   -uiTestStore temporary      fresh store in a unique temporary directory
    ///   -uiTestStorePath <path>     reuse a specific temporary store (relaunch tests)
    ///   -uiTestNow <ISO-8601>       fixed starting clock
    ///   -uiTestTimeZone <id>        fixed calendar timezone
    ///   -uiTestFixture <name>       seed a named fixture (only into a temporary store)
    ///   -uiTestFailNextSave         make the next rating commit fail once
    struct TestHooks {
        var storeURL: URL?
        var now: Date?
        var timeZone: String?
        var fixture: String?
        var failNextSave: Bool

        init(arguments: [String]) {
            func value(after flag: String) -> String? {
                guard let index = arguments.firstIndex(of: flag), arguments.indices.contains(index + 1) else {
                    return nil
                }
                return arguments[index + 1]
            }
            failNextSave = arguments.contains("-uiTestFailNextSave")
            fixture = value(after: "-uiTestFixture")
            timeZone = value(after: "-uiTestTimeZone")
            now = value(after: "-uiTestNow").flatMap { ISO8601DateFormatter().date(from: $0) }
            if let path = value(after: "-uiTestStorePath") {
                let directory = URL(fileURLWithPath: path, isDirectory: true)
                try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                storeURL = directory.appendingPathComponent("learning.store")
            } else if value(after: "-uiTestStore") == "temporary" {
                let directory = FileManager.default.temporaryDirectory
                    .appendingPathComponent("ui-test-\(UUID().uuidString)", isDirectory: true)
                try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                storeURL = directory.appendingPathComponent("learning.store")
            }
        }
    }

    /// Named fixtures for UI tests. Seeding is refused by the store unless it is temporary.
    enum FixtureSeeder {
        enum FixtureError: Error { case unknown(String) }

        static func seed(
            _ name: String, into store: SwiftDataLearningStore, catalog: ContentCatalog, now: Date,
            calendar: LocalCalendar
        ) async throws {
            let onboarded = LearnerSettings(onboardingComplete: true, activeBand: 1)
            switch name {
            case "onboarded":
                try await store.seed(states: [], allowances: [], settings: onboarded)
            case "dueItems":
                // 25 items (band 1 and part of band 2) introduced three days ago and due now: a backlog, so no new words appear.
                let entries = catalog.activeEntries.prefix(25)
                let introduced = now.addingTimeInterval(-3 * 86_400)
                let states = entries.map {
                    LearningState(
                        entryID: $0.id, introducedAt: introduced, lastReviewedAt: introduced,
                        dueAt: now.addingTimeInterval(-3_600), intervalDays: 3, lifetimeRatings: 1,
                        lapseCount: 0,
                        successfulScheduledStreak: 1, establishedAt: nil, lastRating: .knewIt,
                        schedulerVersion: 1
                    )
                }
                try await store.seed(states: states, allowances: [], settings: onboarded)
            case "allowanceUsed":
                // Nothing due and today's five new words already introduced.
                let entries = Array(catalog.activeEntries.filter { $0.band == 1 }.prefix(5))
                let states = entries.map {
                    LearningState(
                        entryID: $0.id, introducedAt: now, lastReviewedAt: now,
                        dueAt: now.addingTimeInterval(3 * 86_400), intervalDays: 3, lifetimeRatings: 1,
                        lapseCount: 0, successfulScheduledStreak: 1, establishedAt: nil, lastRating: .knewIt,
                        schedulerVersion: 1
                    )
                }
                let allowance = DailyAllowance(
                    localDayKey: calendar.dayKey(for: now), timezoneIdentifier: calendar.timeZoneIdentifier,
                    allowanceCeiling: 5, introducedEntryIDs: entries.map(\.id)
                )
                try await store.seed(states: states, allowances: [allowance], settings: onboarded)
            default:
                throw FixtureError.unknown(name)
            }
        }
    }
#endif
