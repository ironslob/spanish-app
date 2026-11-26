import Foundation

public enum Rating: String, Codable, Sendable, CaseIterable {
    case forgot
    case struggled
    case knewIt
    /// Calibration only. Schedules and counts exactly like `knewIt` (ADR 0001).
    case alreadyKnow

    /// Counts as "Knew it" for calibration and progression evidence.
    public var countsAsKnewIt: Bool { self == .knewIt || self == .alreadyKnow }
}

public enum ReviewContext: String, Codable, Sendable, CaseIterable {
    case calibration
    case new
    case scheduled
    case retry
}

/// Per-sense scheduling state. Missing state means the entry is unseen.
public struct LearningState: Codable, Sendable, Equatable {
    public var entryID: String
    public var introducedAt: Date
    public var lastReviewedAt: Date?
    public var dueAt: Date
    public var intervalDays: Int
    /// Every committed rating, including calibration and retries.
    public var lifetimeRatings: Int
    public var lapseCount: Int
    public var successfulScheduledStreak: Int
    /// The first time the Established condition was reached. Never cleared; Established itself is derived.
    public var establishedAt: Date?
    public var lastRating: Rating?
    public var schedulerVersion: Int

    public init(
        entryID: String,
        introducedAt: Date,
        lastReviewedAt: Date?,
        dueAt: Date,
        intervalDays: Int,
        lifetimeRatings: Int,
        lapseCount: Int,
        successfulScheduledStreak: Int,
        establishedAt: Date?,
        lastRating: Rating?,
        schedulerVersion: Int
    ) {
        self.entryID = entryID
        self.introducedAt = introducedAt
        self.lastReviewedAt = lastReviewedAt
        self.dueAt = dueAt
        self.intervalDays = intervalDays
        self.lifetimeRatings = lifetimeRatings
        self.lapseCount = lapseCount
        self.successfulScheduledStreak = successfulScheduledStreak
        self.establishedAt = establishedAt
        self.lastRating = lastRating
        self.schedulerVersion = schedulerVersion
    }

    /// Established is derived, never stored as a permanent flag (architecture.md §2).
    public var isEstablished: Bool {
        intervalDays >= SchedulerV1.establishedMinIntervalDays
            && successfulScheduledStreak >= SchedulerV1.establishedMinStreak
    }
}

/// Append-only record of one committed rating.
public struct ReviewEvent: Codable, Sendable, Equatable, Identifiable {
    public var eventID: UUID
    public var presentationID: UUID
    public var sessionID: UUID
    public var entryID: String
    public var reviewedAt: Date
    public var localDayKey: String
    public var timezoneIdentifier: String
    public var rating: Rating
    public var context: ReviewContext
    public var priorIntervalDays: Int
    public var resultingIntervalDays: Int
    public var resultingDueAt: Date
    public var schedulerVersion: Int

    public var id: UUID { eventID }

    public init(
        eventID: UUID,
        presentationID: UUID,
        sessionID: UUID,
        entryID: String,
        reviewedAt: Date,
        localDayKey: String,
        timezoneIdentifier: String,
        rating: Rating,
        context: ReviewContext,
        priorIntervalDays: Int,
        resultingIntervalDays: Int,
        resultingDueAt: Date,
        schedulerVersion: Int
    ) {
        self.eventID = eventID
        self.presentationID = presentationID
        self.sessionID = sessionID
        self.entryID = entryID
        self.reviewedAt = reviewedAt
        self.localDayKey = localDayKey
        self.timezoneIdentifier = timezoneIdentifier
        self.rating = rating
        self.context = context
        self.priorIntervalDays = priorIntervalDays
        self.resultingIntervalDays = resultingIntervalDays
        self.resultingDueAt = resultingDueAt
        self.schedulerVersion = schedulerVersion
    }

    /// Deterministic order used for "latest N" and "since baseline" queries.
    public static func isOrderedBefore(_ lhs: ReviewEvent, _ rhs: ReviewEvent) -> Bool {
        if lhs.reviewedAt != rhs.reviewedAt { return lhs.reviewedAt < rhs.reviewedAt }
        return lhs.eventID.uuidString < rhs.eventID.uuidString
    }
}

/// Per local day: the performance ceiling (only ever lowered within a day) and distinct entries introduced.
public struct DailyAllowance: Codable, Sendable, Equatable {
    public var localDayKey: String
    public var timezoneIdentifier: String
    public var allowanceCeiling: Int
    public var introducedEntryIDs: [String]

    public init(
        localDayKey: String,
        timezoneIdentifier: String,
        allowanceCeiling: Int,
        introducedEntryIDs: [String] = []
    ) {
        self.localDayKey = localDayKey
        self.timezoneIdentifier = timezoneIdentifier
        self.allowanceCeiling = allowanceCeiling
        self.introducedEntryIDs = introducedEntryIDs
    }
}

public enum CalibrationStatus: String, Codable, Sendable {
    case notStarted
    case inProgress
    case completed
    case skipped
}

public struct CalibrationProgress: Codable, Sendable, Equatable {
    public var status: CalibrationStatus
    public var sessionID: UUID?

    public init(status: CalibrationStatus = .notStarted, sessionID: UUID? = nil) {
        self.status = status
        self.sessionID = sessionID
    }
}

public struct LearnerSettings: Codable, Sendable, Equatable {
    public static let currentSchemaVersion = 1

    public var onboardingComplete: Bool
    public var activeBand: Int
    /// Progression evidence only counts scheduled-review events ordered after this event.
    public var bandEntryBaselineEventID: UUID?
    public var calibration: CalibrationProgress
    public var schemaVersion: Int

    public init(
        onboardingComplete: Bool = false,
        activeBand: Int = 1,
        bandEntryBaselineEventID: UUID? = nil,
        calibration: CalibrationProgress = CalibrationProgress(),
        schemaVersion: Int = LearnerSettings.currentSchemaVersion
    ) {
        self.onboardingComplete = onboardingComplete
        self.activeBand = activeBand
        self.bandEntryBaselineEventID = bandEntryBaselineEventID
        self.calibration = calibration
        self.schemaVersion = schemaVersion
    }
}

/// Everything the pure functions may read. Built by the application services from persistence.
public struct LearningSnapshot: Sendable, Equatable {
    public var catalog: ContentCatalog
    public var states: [String: LearningState]
    public var settings: LearnerSettings
    /// Keyed by `localDayKey`.
    public var allowances: [String: DailyAllowance]
    public var events: [ReviewEvent]

    public init(
        catalog: ContentCatalog,
        states: [String: LearningState] = [:],
        settings: LearnerSettings = LearnerSettings(),
        allowances: [String: DailyAllowance] = [:],
        events: [ReviewEvent] = []
    ) {
        self.catalog = catalog
        self.states = states
        self.settings = settings
        self.allowances = allowances
        self.events = events
    }
}
