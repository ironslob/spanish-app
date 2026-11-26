import Foundation

public enum SessionKind: String, Codable, Sendable {
    case calibration
    case practice
}

public enum SessionStatus: String, Codable, Sendable {
    case active
    case completed
    /// Ended early by the learner. Completed reviews are kept; the current card stays unrated.
    case ended
}

public enum RevealState: String, Codable, Sendable {
    case hidden
    case revealed
}

/// A pending same-session retry. Eligible once `ratedCount` has reached `eligibleAfterRatedCount`,
/// which is the item's last rating plus three other ratings.
public struct RetryRequest: Codable, Sendable, Equatable {
    public var requestOrder: Int
    public var eligibleAfterRatedCount: Int

    public init(requestOrder: Int, eligibleAfterRatedCount: Int) {
        self.requestOrder = requestOrder
        self.eligibleAfterRatedCount = eligibleAfterRatedCount
    }
}

/// Persisted session. Holds enough to resume the exact unanswered card and to reject duplicate commits.
public struct SessionState: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var kind: SessionKind
    public var startedAt: Date
    public var completedAt: Date?
    public var status: SessionStatus
    public var presentationLimit: Int
    public var ratedCount: Int
    /// Immutable snapshot of the due queue at session start (practice) or the calibration cards.
    public var pendingEntryIDs: [String]
    public var retryEligibilityByEntry: [String: RetryRequest]
    public var retriesUsedByEntry: [String: Int]
    public var currentPresentationID: UUID?
    public var currentEntryID: String?
    public var currentContext: ReviewContext?
    public var revealState: RevealState
    public var entryIDsAlreadyPresented: [String]
    public var latestNonRetryRatingByEntry: [String: Rating]
    public var lastRatedEntryID: String?
    public var retryRequestCounter: Int

    public init(
        id: UUID,
        kind: SessionKind,
        startedAt: Date,
        presentationLimit: Int,
        pendingEntryIDs: [String]
    ) {
        self.id = id
        self.kind = kind
        self.startedAt = startedAt
        self.completedAt = nil
        self.status = .active
        self.presentationLimit = presentationLimit
        self.ratedCount = 0
        self.pendingEntryIDs = pendingEntryIDs
        self.retryEligibilityByEntry = [:]
        self.retriesUsedByEntry = [:]
        self.currentPresentationID = nil
        self.currentEntryID = nil
        self.currentContext = nil
        self.revealState = .hidden
        self.entryIDsAlreadyPresented = []
        self.latestNonRetryRatingByEntry = [:]
        self.lastRatedEntryID = nil
        self.retryRequestCounter = 0
    }

    public var isBacklogged: Bool { pendingEntryIDs.count > LearningRules.backlogThreshold }
}

/// One card shown to the learner.
public struct Presentation: Sendable, Equatable {
    public var presentationID: UUID
    public var entryID: String
    public var context: ReviewContext
    /// 1-based number of this presentation within the session.
    public var sequenceNumber: Int
    public var presentationLimit: Int

    public init(
        presentationID: UUID, entryID: String, context: ReviewContext, sequenceNumber: Int,
        presentationLimit: Int
    ) {
        self.presentationID = presentationID
        self.entryID = entryID
        self.context = context
        self.sequenceNumber = sequenceNumber
        self.presentationLimit = presentationLimit
    }
}

public enum NextCardResult: Sendable, Equatable {
    case presentation(Presentation, SessionState)
    case sessionComplete(SessionState)
}

public enum NoWorkReason: Sendable, Equatable {
    /// Nothing is due and today's new-word allowance is used up (or lowered to zero).
    case allowanceUsedToday
    /// No unseen entry exists in any unlocked band. `moreLocked` is true when harder content remains locked.
    case allAvailableIntroduced(moreLocked: Bool)
}

public enum SessionEligibility: Sendable, Equatable {
    case eligible(dueCount: Int, newAvailable: Int)
    case none(NoWorkReason)

    public var isEligible: Bool {
        if case .eligible = self { return true }
        return false
    }
}

public enum MakeSessionResult: Sendable, Equatable {
    case session(SessionState, DailyAllowance)
    case noEligibleWork(NoWorkReason)
}

public struct RatingTransition: Sendable, Equatable {
    public var event: ReviewEvent
    public var state: LearningState
    /// Present when a new word was introduced (context `new`).
    public var allowance: DailyAllowance?
    public var session: SessionState
}
