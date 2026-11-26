import Foundation

/// The pure part of `submitRating`: validates the rating against the session and returns the proposed
/// event, state, allowance and session changes. The application service commits them in one transaction
/// and answers a repeated `presentationID` from the recorded event without calling this again.
public func proposeRating(
    session: SessionState,
    snapshot: LearningSnapshot,
    presentationID: UUID,
    rating: Rating,
    eventID: UUID,
    now: Date,
    calendar: LocalCalendar
) throws -> RatingTransition {
    guard session.status == .active else { throw SessionTransitionError.sessionNotActive }
    guard let currentID = session.currentPresentationID,
        let entryID = session.currentEntryID,
        let context = session.currentContext
    else { throw SessionTransitionError.noCurrentPresentation }
    guard currentID == presentationID else {
        throw SessionTransitionError.unknownPresentation(presentationID)
    }

    if rating == .alreadyKnow {
        // Offered before reveal, on calibration cards only (ADR 0001).
        guard context == .calibration else {
            throw SessionTransitionError.ratingNotAllowed(rating: rating, context: context)
        }
    } else {
        guard session.revealState == .revealed else { throw SessionTransitionError.answerNotRevealed }
    }
    guard snapshot.catalog.entry(entryID) != nil else {
        throw SessionTransitionError.unknownEntry(entryID: entryID)
    }

    let result = try schedule(
        entryID: entryID,
        state: snapshot.states[entryID],
        rating: rating,
        context: context,
        now: now
    )

    let event = ReviewEvent(
        eventID: eventID,
        presentationID: presentationID,
        sessionID: session.id,
        entryID: entryID,
        reviewedAt: now,
        localDayKey: calendar.dayKey(for: now),
        timezoneIdentifier: calendar.timeZoneIdentifier,
        rating: rating,
        context: context,
        priorIntervalDays: result.priorIntervalDays,
        resultingIntervalDays: result.state.intervalDays,
        resultingDueAt: result.state.dueAt,
        schedulerVersion: SchedulerV1.version
    )

    var updated = session
    updated.ratedCount += 1
    updated.lastRatedEntryID = entryID
    updated.currentPresentationID = nil
    updated.currentEntryID = nil
    updated.currentContext = nil
    updated.revealState = .hidden
    if context != .retry { updated.latestNonRetryRatingByEntry[entryID] = rating }

    if context == .retry {
        updated.retriesUsedByEntry[entryID, default: 0] += 1
        updated.retryEligibilityByEntry[entryID] = nil
    }
    if result.requestsRetry, updated.retriesUsedByEntry[entryID, default: 0] < LearningRules.maxRetriesPerItem
    {
        updated.retryRequestCounter += 1
        updated.retryEligibilityByEntry[entryID] = RetryRequest(
            requestOrder: updated.retryRequestCounter,
            eligibleAfterRatedCount: updated.ratedCount + LearningRules.retryMinimumInterveningRatings
        )
    }

    // Only a rated `new` presentation consumes allowance. Calibration and unrated exposures never do.
    var allowance: DailyAllowance?
    if context == .new {
        let view = allowanceView(snapshot: snapshot, now: now, calendar: calendar, atSessionStart: false)
        var record =
            snapshot.allowances[view.dayKey]
            ?? DailyAllowance(
                localDayKey: view.dayKey,
                timezoneIdentifier: calendar.timeZoneIdentifier,
                allowanceCeiling: view.ceiling
            )
        if !record.introducedEntryIDs.contains(entryID) { record.introducedEntryIDs.append(entryID) }
        allowance = record
    }

    return RatingTransition(event: event, state: result.state, allowance: allowance, session: updated)
}
