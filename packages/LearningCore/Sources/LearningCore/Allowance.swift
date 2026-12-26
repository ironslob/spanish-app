import Foundation

/// Distinct new entries committed in `sessionID`.
/// Same-session retries and calibration events do not count (ADR 0021).
public func newItemsIntroducedInSession(sessionID: UUID, events: [ReviewEvent]) -> Int {
    Set(
        events
            .filter { $0.sessionID == sessionID && $0.context == .new }
            .map(\.entryID)
    ).count
}

/// How many more unseen entries may be introduced in this practice session (ADR 0021).
///
/// There is no daily cap on practice or new items; each non-backlogged session introduces up to
/// `LearningRules.sessionNewItemLimit` new entries, and unlimited sessions may be started in one day.
public func remainingSessionNewItemAllowance(session: SessionState, snapshot: LearningSnapshot) -> Int {
    guard !session.isBacklogged else { return 0 }
    let introduced = newItemsIntroducedInSession(sessionID: session.id, events: snapshot.events)
    return max(0, LearningRules.sessionNewItemLimit - introduced)
}
