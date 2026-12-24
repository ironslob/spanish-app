import Foundation

// MARK: - Due queue

/// Entry IDs that are due now (`dueAt <= now`), active, ordered by `dueAt` then `entryID`.
/// Retired entries and orphaned states (IDs missing from the catalogue) never enter a queue.
func dueEntryIDs(snapshot: LearningSnapshot, now: Date) -> [String] {
    snapshot.states.values
        .filter { $0.dueAt <= now && snapshot.catalog.isActive($0.entryID) }
        .sorted { ($0.dueAt, $0.entryID) < ($1.dueAt, $1.entryID) }
        .map(\.entryID)
}

// MARK: - New-item selection

/// Unseen, active entries in unlocked bands (1...activeBand), grouped by band.
private func unseenByBand(snapshot: LearningSnapshot, excluding presented: Set<String>) -> [Int:
    [VocabularyEntry]]
{
    let active = snapshot.settings.activeBand
    var result: [Int: [VocabularyEntry]] = [:]
    for entry in snapshot.catalog.activeEntries
    where entry.band <= active && snapshot.states[entry.id] == nil && !presented.contains(entry.id) {
        result[entry.band, default: []].append(entry)
    }
    return result  // activeEntries is already sorted by band, rank, id
}

/// Chooses the next new word.
///
/// With `activeBand > 1`, every fifth new introduction (ordinal counted from `new` review events, so
/// calibration is excluded) comes from the lowest lower band that still has unseen entries. Otherwise
/// the active band is used. If the chosen band is exhausted, the lowest unlocked band with unseen entries
/// is used. A higher band is never unlocked because content is missing. Within a band: usefulness rank,
/// then stable ID.
func selectNewEntry(snapshot: LearningSnapshot, excluding presented: Set<String>) -> VocabularyEntry? {
    let unseen = unseenByBand(snapshot: snapshot, excluding: presented)
    guard !unseen.isEmpty else { return nil }
    let active = snapshot.settings.activeBand
    let ordinal = 1 + snapshot.events.filter { $0.context == .new }.count

    if active > LearningRules.minBand, ordinal % LearningRules.foundationalEvery == 0 {
        if let lower = (LearningRules.minBand..<active).first(where: { unseen[$0]?.isEmpty == false }) {
            return unseen[lower]?.first
        }
    }
    if let inActive = unseen[active]?.first { return inActive }
    for band in LearningRules.minBand...active {
        if let first = unseen[band]?.first { return first }
    }
    return nil
}

/// True when a harder, still-locked band has unseen active content.
private func lockedContentRemains(snapshot: LearningSnapshot) -> Bool {
    snapshot.catalog.activeEntries.contains {
        $0.band > snapshot.settings.activeBand && snapshot.states[$0.id] == nil
    }
}

// MARK: - Eligibility

/// Whether practice is possible right now, and if not, why not.
public func evaluateEligibility(
    snapshot: LearningSnapshot,
    now: Date,
    calendar: LocalCalendar
) -> SessionEligibility {
    let due = dueEntryIDs(snapshot: snapshot, now: now)
    let allowance = allowanceView(snapshot: snapshot, now: now, calendar: calendar, atSessionStart: true)
    let backlogged = due.count > LearningRules.backlogThreshold
    let remaining = backlogged ? 0 : allowance.remaining
    let hasCandidate = selectNewEntry(snapshot: snapshot, excluding: []) != nil
    let newAvailable = hasCandidate ? remaining : 0

    if !due.isEmpty || newAvailable > 0 {
        return .eligible(dueCount: due.count, newAvailable: newAvailable)
    }
    if !hasCandidate {
        return .none(.allAvailableIntroduced(moreLocked: lockedContentRemains(snapshot: snapshot)))
    }
    return .none(.allowanceUsedToday)
}

// MARK: - Session creation

/// Creates a practice session from a snapshot of the due queue, or reports that there is no work.
/// Returns the daily allowance record to persist (the stored ceiling can only fall within a day).
public func makeSession(
    snapshot: LearningSnapshot,
    now: Date,
    calendar: LocalCalendar,
    ids: some IDGenerating
) -> MakeSessionResult {
    switch evaluateEligibility(snapshot: snapshot, now: now, calendar: calendar) {
    case .none(let reason):
        return .noEligibleWork(reason)
    case .eligible:
        let due = dueEntryIDs(snapshot: snapshot, now: now)
        let allowance = allowanceView(snapshot: snapshot, now: now, calendar: calendar, atSessionStart: true)
        let record = DailyAllowance(
            localDayKey: allowance.dayKey,
            timezoneIdentifier: calendar.timeZoneIdentifier,
            allowanceCeiling: allowance.ceiling,
            introducedEntryIDs: snapshot.allowances[allowance.dayKey]?.introducedEntryIDs ?? []
        )
        let session = SessionState(
            id: ids.newID(),
            kind: .practice,
            startedAt: now,
            presentationLimit: LearningRules.sessionPresentationLimit,
            pendingEntryIDs: due
        )
        return .session(session, record)
    }
}

/// Creates the calibration session: the 12 manifest IDs, band 1 to 3, easier to harder.
/// Returns nil when the manifest doesn't provide usable calibration cards.
public func makeCalibrationSession(
    catalog: ContentCatalog,
    now: Date,
    ids: some IDGenerating
) -> SessionState? {
    let cards = catalog.manifest.orderedCalibrationIDs.filter { catalog.isActive($0) }
    guard !cards.isEmpty else { return nil }
    return SessionState(
        id: ids.newID(),
        kind: .calibration,
        startedAt: now,
        presentationLimit: LearningRules.calibrationCardCount,
        pendingEntryIDs: cards
    )
}

// MARK: - Next card

/// Chooses what to show next and returns the updated session (with the new presentation recorded so a
/// relaunch resumes the exact card), or reports completion.
///
/// Order: the card already on screen (resume), an eligible retry (oldest request first), the next due
/// item not yet presented, then an unseen item if allowance remains. Never waits for retry eligibility.
/// A calibration session never presents retries: it ends when the 12 sample cards have a first rating.
public func nextCard(
    session: SessionState,
    snapshot: LearningSnapshot,
    now: Date,
    calendar: LocalCalendar,
    ids: some IDGenerating
) -> NextCardResult {
    guard session.status == .active else { return .sessionComplete(session) }

    if let presentationID = session.currentPresentationID,
        let entryID = session.currentEntryID,
        let context = session.currentContext
    {
        return .presentation(
            Presentation(
                presentationID: presentationID,
                entryID: entryID,
                context: context,
                sequenceNumber: session.ratedCount + 1,
                presentationLimit: session.presentationLimit
            ),
            session
        )
    }

    guard session.ratedCount < session.presentationLimit else {
        return .sessionComplete(complete(session, at: now))
    }

    // 1. Eligible retry, oldest request first. Re-check retirement before showing.
    // Calibration never retries: a miss means the word was not known, and the check is 12 cards.
    if session.kind != .calibration {
        let eligibleRetry = session.retryEligibilityByEntry
            .filter {
                session.ratedCount >= $0.value.eligibleAfterRatedCount
                    && $0.key != session.lastRatedEntryID
                    && snapshot.catalog.isActive($0.key)
            }
            .min { $0.value.requestOrder < $1.value.requestOrder }
        if let eligibleRetry {
            return present(session, entryID: eligibleRetry.key, context: .retry, ids: ids)
        }
    }

    let presented = Set(session.entryIDsAlreadyPresented)

    if session.kind == .calibration {
        if let next = session.pendingEntryIDs.first(where: {
            !presented.contains($0) && snapshot.catalog.isActive($0)
        }) {
            return present(session, entryID: next, context: .calibration, ids: ids)
        }
        return .sessionComplete(complete(session, at: now))
    }

    // 2. Next due item not yet presented this session. Re-check that it is still due and not retired.
    if let next = session.pendingEntryIDs.first(where: { id in
        guard !presented.contains(id), snapshot.catalog.isActive(id), let state = snapshot.states[id] else {
            return false
        }
        return state.dueAt <= now
    }) {
        return present(session, entryID: next, context: .scheduled, ids: ids)
    }

    // 3. An unseen item, if allowance remains. A backlog at session start means no new items this session.
    if !session.isBacklogged {
        let allowance = allowanceView(snapshot: snapshot, now: now, calendar: calendar, atSessionStart: false)
        if allowance.remaining > 0,
            let entry = selectNewEntry(snapshot: snapshot, excluding: presented)
        {
            return present(session, entryID: entry.id, context: .new, ids: ids)
        }
    }

    // 4. Otherwise finish. Unresolved retries stay due on their already scheduled date.
    return .sessionComplete(complete(session, at: now))
}

private func present(
    _ session: SessionState,
    entryID: String,
    context: ReviewContext,
    ids: some IDGenerating
) -> NextCardResult {
    var updated = session
    let presentationID = ids.newID()
    updated.currentPresentationID = presentationID
    updated.currentEntryID = entryID
    updated.currentContext = context
    updated.revealState = .hidden
    if !updated.entryIDsAlreadyPresented.contains(entryID) {
        updated.entryIDsAlreadyPresented.append(entryID)
    }
    return .presentation(
        Presentation(
            presentationID: presentationID,
            entryID: entryID,
            context: context,
            sequenceNumber: session.ratedCount + 1,
            presentationLimit: session.presentationLimit
        ),
        updated
    )
}

private func complete(_ session: SessionState, at now: Date) -> SessionState {
    var updated = session
    updated.status = .completed
    updated.completedAt = now
    updated.currentPresentationID = nil
    updated.currentEntryID = nil
    updated.currentContext = nil
    updated.revealState = .hidden
    return updated
}

/// Marks the end of a session early (End session). Completed reviews are kept; the current card is not rated.
public func endSession(_ session: SessionState, at now: Date) -> SessionState {
    var updated = session
    guard updated.status == .active else { return updated }
    updated.status = .ended
    updated.completedAt = now
    updated.currentPresentationID = nil
    updated.currentEntryID = nil
    updated.currentContext = nil
    updated.revealState = .hidden
    return updated
}

/// Records that the answer is now visible. Idempotent.
public func revealCurrentCard(_ session: SessionState) throws -> SessionState {
    guard session.status == .active else { throw SessionTransitionError.sessionNotActive }
    guard session.currentPresentationID != nil else { throw SessionTransitionError.noCurrentPresentation }
    var updated = session
    updated.revealState = .revealed
    return updated
}
