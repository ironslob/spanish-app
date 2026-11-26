import Foundation

/// The performance-derived daily ceiling for new words (architecture.md §5).
///
/// Uses the most recent 20 non-retry, non-calibration ratings. Each event carries its actual rating, so
/// repeated presentations (retries) are excluded by context. With fewer than 10 qualifying events the
/// base ceiling applies. Ratios use integer arithmetic so 0.60 and 0.80 are exact boundaries.
public func dailyCeiling(events: [ReviewEvent]) -> Int {
    let qualifying =
        events
        .filter { $0.context == .new || $0.context == .scheduled }
        .sorted(by: ReviewEvent.isOrderedBefore)
        .suffix(LearningRules.ceilingSampleSize)
    let total = qualifying.count
    guard total >= LearningRules.ceilingMinimumEvents else { return LearningRules.baseDailyCeiling }
    let knew = qualifying.filter { $0.rating == .knewIt }.count
    if knew * 100 < LearningRules.ceilingZeroBelowPercent * total { return 0 }
    if knew * 100 < LearningRules.ceilingFullFromPercent * total { return LearningRules.reducedCeiling }
    return LearningRules.baseDailyCeiling
}

/// Allowance values for one local day.
struct AllowanceView {
    var dayKey: String
    var ceiling: Int
    var introducedToday: Int
    var remaining: Int { max(0, ceiling - introducedToday) }
}

/// Resolves the ceiling in effect for the local day of `now`.
///
/// At session start the ceiling is the lower of the stored value and the freshly calculated one, so it
/// can only fall within a day. During a session the stored value is used unchanged. If no record exists
/// yet (a new local day), the freshly calculated ceiling applies.
func allowanceView(
    snapshot: LearningSnapshot,
    now: Date,
    calendar: LocalCalendar,
    atSessionStart: Bool
) -> AllowanceView {
    let dayKey = calendar.dayKey(for: now)
    let stored = snapshot.allowances[dayKey]
    let calculated = dailyCeiling(events: snapshot.events)
    let ceiling: Int
    if let stored {
        ceiling = atSessionStart ? min(stored.allowanceCeiling, calculated) : stored.allowanceCeiling
    } else {
        ceiling = calculated
    }
    return AllowanceView(
        dayKey: dayKey,
        ceiling: ceiling,
        introducedToday: Set(stored?.introducedEntryIDs ?? []).count
    )
}
