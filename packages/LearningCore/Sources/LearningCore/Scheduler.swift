import Foundation

public struct ScheduleResult: Sendable, Equatable {
    public var state: LearningState
    public var priorIntervalDays: Int
    /// A Forgot asks for a same-session retry. The session decides whether the per-item limit allows it.
    public var requestsRetry: Bool
}

/// Scheduler v1 (architecture.md §4). Intervals are elapsed 24-hour periods measured from `now`,
/// the actual rating time, independent of daylight saving.
public func schedule(
    entryID: String,
    state: LearningState?,
    rating: Rating,
    context: ReviewContext,
    now: Date
) throws -> ScheduleResult {
    if rating == .alreadyKnow && context != .calibration {
        throw SessionTransitionError.ratingNotAllowed(rating: rating, context: context)
    }

    switch context {
    case .calibration, .new:
        guard state == nil else {
            throw SessionTransitionError.invalidContext(
                context: context, reason: "\(entryID) has already been rated"
            )
        }
        let interval: Int
        let streak: Int
        switch rating {
        case .forgot, .struggled:
            interval = 1
            streak = 0
        case .knewIt, .alreadyKnow:
            interval = SchedulerV1.firstKnewItIntervalDays
            streak = 1
        }
        let created = LearningState(
            entryID: entryID,
            introducedAt: now,
            lastReviewedAt: now,
            dueAt: due(from: now, days: interval),
            intervalDays: interval,
            lifetimeRatings: 1,
            lapseCount: 0,
            successfulScheduledStreak: streak,
            establishedAt: nil,
            lastRating: rating,
            schedulerVersion: SchedulerV1.version
        )
        // A first practice miss asks for a same-session retry. Calibration is a starting check of
        // words the learner may never have known, so a miss is scheduled for tomorrow and the
        // check moves on (ADR 0017).
        return ScheduleResult(
            state: created, priorIntervalDays: 0,
            requestsRetry: rating == .forgot && context != .calibration
        )

    case .scheduled:
        guard var next = state else { throw SessionTransitionError.missingLearningState(entryID: entryID) }
        let previous = next.intervalDays
        switch rating {
        case .forgot:
            next.intervalDays = 1
            next.successfulScheduledStreak = 0
            next.lapseCount += 1
        case .struggled:
            next.intervalDays = max(1, previous / 2)  // floor(previous × 0.5)
            next.successfulScheduledStreak = 0
        case .knewIt:
            next.intervalDays = min(
                SchedulerV1.maxIntervalDays, max(SchedulerV1.minimumKnewItIntervalDays, previous * 2))
            next.successfulScheduledStreak += 1
        case .alreadyKnow:
            throw SessionTransitionError.ratingNotAllowed(rating: rating, context: context)
        }
        next.dueAt = due(from: now, days: next.intervalDays)
        next.lastReviewedAt = now
        next.lifetimeRatings += 1
        next.lastRating = rating
        next.schedulerVersion = SchedulerV1.version
        if next.isEstablished && next.establishedAt == nil { next.establishedAt = now }
        return ScheduleResult(state: next, priorIntervalDays: previous, requestsRetry: rating == .forgot)

    case .retry:
        guard var next = state else { throw SessionTransitionError.missingLearningState(entryID: entryID) }
        // A retry never changes the interval, due date, streak or lapse count: immediate repetition
        // must not masquerade as long-term retention. Only the history fields move.
        let previous = next.intervalDays
        next.lastReviewedAt = now
        next.lifetimeRatings += 1
        next.lastRating = rating
        return ScheduleResult(state: next, priorIntervalDays: previous, requestsRetry: rating == .forgot)
    }
}

private func due(from instant: Date, days: Int) -> Date {
    instant.addingTimeInterval(TimeInterval(days) * SchedulerV1.secondsPerDay)
}
