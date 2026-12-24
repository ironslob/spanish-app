import Foundation
import Testing

@testable import LearningCore

@Suite("Scheduler v1")
struct SchedulerV1Tests {
    struct ScheduledCase: Sendable, CustomTestStringConvertible {
        var name: String
        var interval: Int
        var streak: Int
        var rating: Rating
        var expectedInterval: Int
        var expectedStreak: Int
        var expectedLapseDelta: Int
        var expectedRetry: Bool
        var testDescription: String { name }
    }

    static let scheduledCases: [ScheduledCase] = [
        .init(
            name: "interval 3 + Knew it -> 6 (case 2)", interval: 3, streak: 1, rating: .knewIt,
            expectedInterval: 6, expectedStreak: 2, expectedLapseDelta: 0, expectedRetry: false),
        .init(
            name: "interval 21 + Struggled -> 10, streak 0 (case 3)", interval: 21, streak: 3,
            rating: .struggled, expectedInterval: 10, expectedStreak: 0, expectedLapseDelta: 0,
            expectedRetry: false),
        .init(
            name: "interval 21 + Forgot -> 1, streak 0, one lapse (case 4)", interval: 21, streak: 3,
            rating: .forgot, expectedInterval: 1, expectedStreak: 0, expectedLapseDelta: 1,
            expectedRetry: true),
        .init(
            name: "interval 1 + Struggled stays 1", interval: 1, streak: 0, rating: .struggled,
            expectedInterval: 1, expectedStreak: 0, expectedLapseDelta: 0, expectedRetry: false),
        .init(
            name: "interval 1 + Knew it -> minimum 3", interval: 1, streak: 0, rating: .knewIt,
            expectedInterval: 3, expectedStreak: 1, expectedLapseDelta: 0, expectedRetry: false),
        .init(
            name: "interval 90 + Knew it -> 180 (cap)", interval: 90, streak: 4, rating: .knewIt,
            expectedInterval: 180, expectedStreak: 5, expectedLapseDelta: 0, expectedRetry: false),
        .init(
            name: "interval 120 + Knew it -> 180 (capped)", interval: 120, streak: 4, rating: .knewIt,
            expectedInterval: 180, expectedStreak: 5, expectedLapseDelta: 0, expectedRetry: false),
        .init(
            name: "interval 180 + Knew it stays 180", interval: 180, streak: 9, rating: .knewIt,
            expectedInterval: 180, expectedStreak: 10, expectedLapseDelta: 0, expectedRetry: false),
        .init(
            name: "interval 5 + Struggled -> floor(2.5) = 2", interval: 5, streak: 2, rating: .struggled,
            expectedInterval: 2, expectedStreak: 0, expectedLapseDelta: 0, expectedRetry: false),
        .init(
            name: "interval 2 + Struggled -> 1", interval: 2, streak: 1, rating: .struggled,
            expectedInterval: 1, expectedStreak: 0, expectedLapseDelta: 0, expectedRetry: false),
    ]

    @Test("Scheduled reviews", arguments: scheduledCases)
    func scheduledReview(_ testCase: ScheduledCase) throws {
        let now = instant("2027-02-01T10:00:00Z")
        let state = makeState(
            "e1-01", interval: testCase.interval, streak: testCase.streak, due: now.addingTimeInterval(-day),
            lapses: 2)
        let result = try schedule(
            entryID: "e1-01", state: state, rating: testCase.rating, context: .scheduled, now: now)
        #expect(result.state.intervalDays == testCase.expectedInterval)
        #expect(result.state.successfulScheduledStreak == testCase.expectedStreak)
        #expect(result.state.lapseCount == 2 + testCase.expectedLapseDelta)
        #expect(result.requestsRetry == testCase.expectedRetry)
        // Due date is computed from the actual rating time, not the previous due date.
        #expect(result.state.dueAt == now.addingTimeInterval(TimeInterval(testCase.expectedInterval) * day))
        #expect(result.state.lastRating == testCase.rating)
        #expect(result.state.lifetimeRatings == 2)
        #expect(result.priorIntervalDays == testCase.interval)
    }

    struct FirstCase: Sendable, CustomTestStringConvertible {
        var rating: Rating
        var context: ReviewContext
        var interval: Int
        var streak: Int
        var retry: Bool
        var testDescription: String { "\(context.rawValue) \(rating.rawValue)" }
    }

    static let firstCases: [FirstCase] = [
        .init(rating: .forgot, context: .new, interval: 1, streak: 0, retry: true),
        .init(rating: .struggled, context: .new, interval: 1, streak: 0, retry: false),
        .init(rating: .knewIt, context: .new, interval: 3, streak: 1, retry: false),
        .init(rating: .forgot, context: .calibration, interval: 1, streak: 0, retry: false),
        .init(rating: .struggled, context: .calibration, interval: 1, streak: 0, retry: false),
        .init(rating: .knewIt, context: .calibration, interval: 3, streak: 1, retry: false),
        .init(rating: .alreadyKnow, context: .calibration, interval: 3, streak: 1, retry: false),
    ]

    @Test("First rated presentation", arguments: firstCases)
    func firstRated(_ testCase: FirstCase) throws {
        let now = instant("2027-02-01T10:00:00Z")
        let result = try schedule(
            entryID: "e1-01", state: nil, rating: testCase.rating, context: testCase.context, now: now)
        #expect(result.state.intervalDays == testCase.interval)
        #expect(result.state.successfulScheduledStreak == testCase.streak)
        #expect(result.state.lapseCount == 0)
        #expect(result.requestsRetry == testCase.retry)
        #expect(result.state.introducedAt == now)
        #expect(result.state.lifetimeRatings == 1)
        #expect(result.state.schedulerVersion == 1)
    }

    @Test("Case 1: unseen + Knew it at T is due at T + 3 days")
    func firstKnewItDueInThreeDays() throws {
        let result = try schedule(entryID: "e1-01", state: nil, rating: .knewIt, context: .new, now: t0)
        #expect(result.state.dueAt == t0.addingTimeInterval(3 * day))
    }

    @Test("Case 5: retry after Forgot then Knew it leaves the one-day schedule unchanged")
    func retryKnewItKeepsSchedule() throws {
        let first = try schedule(entryID: "e1-01", state: nil, rating: .forgot, context: .new, now: t0)
        let later = t0.addingTimeInterval(120)
        let retry = try schedule(
            entryID: "e1-01", state: first.state, rating: .knewIt, context: .retry, now: later)
        #expect(retry.state.intervalDays == 1)
        #expect(retry.state.dueAt == first.state.dueAt)
        #expect(retry.state.successfulScheduledStreak == 0)
        #expect(retry.state.lapseCount == 0)
        #expect(retry.state.lastRating == .knewIt)
        #expect(retry.state.lifetimeRatings == 2)
        #expect(retry.state.lastReviewedAt == later)
        #expect(!retry.requestsRetry)
    }

    @Test("A retry Forgot requests another retry but changes no long-term field")
    func retryForgot() throws {
        let state = makeState("e1-01", interval: 6, streak: 2, due: t0.addingTimeInterval(6 * day), lapses: 1)
        let retry = try schedule(entryID: "e1-01", state: state, rating: .forgot, context: .retry, now: t0)
        #expect(retry.requestsRetry)
        #expect(retry.state.intervalDays == 6)
        #expect(retry.state.successfulScheduledStreak == 2)
        #expect(retry.state.lapseCount == 1)
        #expect(retry.state.dueAt == state.dueAt)
    }

    @Test("Already know is only valid in calibration")
    func alreadyKnowRestricted() {
        let state = makeState("e1-01", due: t0)
        #expect(throws: SessionTransitionError.self) {
            try schedule(entryID: "e1-01", state: nil, rating: .alreadyKnow, context: .new, now: t0)
        }
        #expect(throws: SessionTransitionError.self) {
            try schedule(entryID: "e1-01", state: state, rating: .alreadyKnow, context: .scheduled, now: t0)
        }
        #expect(throws: SessionTransitionError.self) {
            try schedule(entryID: "e1-01", state: state, rating: .alreadyKnow, context: .retry, now: t0)
        }
    }

    @Test("Scheduled and retry contexts need an existing state; first contexts reject one")
    func contextPreconditions() {
        #expect(throws: SessionTransitionError.self) {
            try schedule(entryID: "x", state: nil, rating: .knewIt, context: .scheduled, now: t0)
        }
        #expect(throws: SessionTransitionError.self) {
            try schedule(entryID: "x", state: nil, rating: .knewIt, context: .retry, now: t0)
        }
        #expect(throws: SessionTransitionError.self) {
            try schedule(
                entryID: "x", state: makeState("x", due: t0), rating: .knewIt, context: .new, now: t0)
        }
    }

    // MARK: Established

    @Test("Established needs interval >= 21 and streak >= 3, and is derived")
    func establishedDefinition() {
        #expect(!makeState("a", interval: 20, streak: 3, due: t0).isEstablished)
        #expect(!makeState("a", interval: 21, streak: 2, due: t0).isEstablished)
        #expect(makeState("a", interval: 21, streak: 3, due: t0).isEstablished)
    }

    @Test(
        "establishedAt records the first time the condition holds and is never cleared; a lapse removes Established"
    )
    func establishedAtAndLapse() throws {
        // First Knew it: 3 days, streak 1.
        var state = try schedule(entryID: "a", state: nil, rating: .knewIt, context: .new, now: t0).state
        var now = t0
        for _ in 0..<3 {  // 3 -> 6 -> 12 -> 24; streaks 2, 3, 4
            now = now.addingTimeInterval(day * Double(state.intervalDays))
            state = try schedule(entryID: "a", state: state, rating: .knewIt, context: .scheduled, now: now)
                .state
        }
        #expect(state.intervalDays == 24)
        #expect(state.isEstablished)
        let reached = try #require(state.establishedAt)

        now = now.addingTimeInterval(day * 24)
        let lapsed = try schedule(entryID: "a", state: state, rating: .forgot, context: .scheduled, now: now)
            .state
        #expect(!lapsed.isEstablished)
        #expect(lapsed.intervalDays == 1)
        #expect(lapsed.lapseCount == 1)
        #expect(lapsed.establishedAt == reached)
    }

    @Test("Intervals are elapsed 24-hour periods and do not follow daylight saving")
    func dstDoesNotShiftDue() throws {
        // London clocks go forward at 01:00 UTC on 28 March 2027.
        let before = instant("2027-03-26T12:00:00Z")
        let result = try schedule(entryID: "a", state: nil, rating: .knewIt, context: .new, now: before)
        #expect(result.state.dueAt == before.addingTimeInterval(3 * day))
        #expect(result.state.dueAt == instant("2027-03-29T12:00:00Z"))
    }
}
