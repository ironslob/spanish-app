import Foundation

/// Scheduler v1 constants. Changing any behaviour needs a new scheduler version and an ADR.
public enum SchedulerV1 {
    public static let version = 1
    public static let secondsPerDay: TimeInterval = 86_400
    public static let maxIntervalDays = 180
    public static let establishedMinIntervalDays = 21
    public static let establishedMinStreak = 3
    public static let firstKnewItIntervalDays = 3
    public static let minimumKnewItIntervalDays = 3
}

/// Queue, allowance and progression thresholds (architecture.md §4–§6). Product defaults, versioned.
public enum LearningRules {
    public static let sessionPresentationLimit = 20
    public static let calibrationCardCount = 12
    public static let calibrationCardsPerBand = 4
    /// A calibration session is the 12 sample cards. Same-session retries are not used (ADR 0017).
    public static let calibrationSessionLimit = calibrationCardCount
    public static let backlogThreshold = 20
    public static let retryMinimumInterveningRatings = 3
    public static let maxRetriesPerItem = 2

    public static let baseDailyCeiling = 5
    public static let ceilingSampleSize = 20
    public static let ceilingMinimumEvents = 10
    /// Integer percentages, to avoid floating-point errors at the 0.60 and 0.80 boundaries.
    public static let ceilingZeroBelowPercent = 60
    public static let ceilingFullFromPercent = 80
    public static let reducedCeiling = 2

    public static let foundationalEvery = 5
    public static let minBand = 1
    public static let maxBand = 3

    public static let promotionMinIntroduced = 30
    public static let promotionMinEstablished = 20
    public static let promotionWindow = 30
    public static let promotionMinKnewItPercent = 80
    public static let promotionMinSpanDays = 7

    public static let calibrationQualifyingKnewIt = 3  // of 4
}
