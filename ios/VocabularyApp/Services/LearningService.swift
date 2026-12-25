import Foundation
import LearningCore
import OSLog

/// What Home shows. Derived from LearningCore; the view only renders it.
struct HomeState: Sendable, Equatable {
    enum Phase: Sendable, Equatable {
        case needsOnboarding
        /// An unfinished session exists: offer to resume or end it.
        case activeSession(SessionKind)
        case ready(SessionEligibility)
    }

    var phase: Phase
    var introduced: Int
    var established: Int
    var due: Int
}

/// The card currently awaiting an answer, with the content the view needs.
struct CardContent: Sendable, Equatable {
    var presentationID: UUID
    var entry: VocabularyEntry
    var context: ReviewContext
    var isRevealed: Bool
    var kind: SessionKind
    /// "7 of up to 20", or "n of 12" during calibration.
    var counterText: String
}

struct SessionSummary: Sendable, Equatable {
    var kind: SessionKind
    var uniqueItems: Int
    var newlyIntroduced: Int
    var ratingCounts: [Rating: Int]
    var canPractiseMore: Bool
    var endedEarly: Bool
}

enum CardStep: Sendable, Equatable {
    case card(CardContent)
    case finished(SessionSummary)
}

enum StartResult: Sendable, Equatable {
    case started
    case resumed
    case noEligibleWork(NoWorkReason)
}

enum RatingReceipt: Sendable, Equatable {
    case committed
    case alreadyRecorded
}

enum ServiceError: Error, Equatable, CustomStringConvertible {
    case onboardingRequired
    case noActiveSession
    case presentationNotCurrent

    var description: String {
        switch self {
        case .onboardingRequired: return "Choose how much Spanish you know first."
        case .noActiveSession: return "There is no active session."
        case .presentationNotCurrent: return "That card is no longer the current card."
        }
    }
}

/// Session lifecycle, onboarding and rating transactions. One actor, so every operation is serialised;
/// every decision comes from LearningCore and every write goes through the store.
actor LearningService {
    private let store: any LearningStore
    private let catalog: ContentCatalog
    private let clock: any LearningClock
    private let calendarProvider: CalendarProvider
    private let ids: any IDGenerating
    private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "app", category: "learning")

    init(
        store: any LearningStore,
        catalog: ContentCatalog,
        clock: any LearningClock,
        calendarProvider: CalendarProvider,
        ids: any IDGenerating = RandomIDs()
    ) {
        self.store = store
        self.catalog = catalog
        self.clock = clock
        self.calendarProvider = calendarProvider
        self.ids = ids
    }

    // MARK: Home

    func home() async throws -> HomeState {
        let snapshot = try await store.loadSnapshot(catalog: catalog)
        let active = try await store.loadActiveSession()
        let now = clock.now()
        let calendar = calendarProvider.calendar()
        // Preview any pending promotion so Home matches what the next session will do.
        let previewed = promoted(snapshot).snapshot
        let progress = calculateProgress(snapshot: previewed, now: now, calendar: calendar)
        let phase: HomeState.Phase
        if let active {
            phase = .activeSession(active.kind)
        } else if !snapshot.settings.onboardingComplete {
            phase = .needsOnboarding
        } else {
            phase = .ready(progress.eligibility)
        }
        return HomeState(
            phase: phase, introduced: progress.introduced, established: progress.established,
            due: progress.due)
    }

    // MARK: Onboarding

    /// "Beginner": start at band 1 with no calibration.
    func chooseBeginner() async throws {
        var settings = try await store.loadSnapshot(catalog: catalog).settings
        settings.onboardingComplete = true
        settings.activeBand = LearningRules.minBand
        settings.calibration = CalibrationProgress(status: .skipped, sessionID: nil)
        try await store.saveSettings(settings)
    }

    /// "Know some Spanish": 12 calibration cards. Onboarding completes when calibration completes or is skipped.
    func startCalibration() async throws {
        if try await store.loadActiveSession() != nil { return }
        guard var session = makeCalibrationSession(catalog: catalog, now: clock.now(), ids: ids) else {
            // No usable calibration cards (content problem): fall back to the simple start.
            try await chooseBeginner()
            return
        }
        session.revealState = .hidden
        var settings = try await store.loadSnapshot(catalog: catalog).settings
        settings.calibration = CalibrationProgress(status: .inProgress, sessionID: session.id)
        try await store.saveSession(session, allowance: nil, settings: settings)
    }

    /// "Skip and start simple": keeps completed calibration ratings, ends the session, starts at band 1.
    func skipCalibration() async throws {
        var settings = try await store.loadSnapshot(catalog: catalog).settings
        if let session = try await store.loadActiveSession(), session.kind == .calibration {
            let ended = endSession(session, at: clock.now())
            settings.onboardingComplete = true
            settings.activeBand = LearningRules.minBand
            settings.calibration = CalibrationProgress(status: .skipped, sessionID: session.id)
            try await store.saveSession(ended, allowance: nil, settings: settings)
        }
    }

    // MARK: Sessions

    @discardableResult
    func startPractice() async throws -> StartResult {
        if try await store.loadActiveSession() != nil { return .resumed }
        let snapshot = try await store.loadSnapshot(catalog: catalog)
        guard snapshot.settings.onboardingComplete else { throw ServiceError.onboardingRequired }
        let now = clock.now()
        let calendar = calendarProvider.calendar()
        // Band progress is evaluated at session start, before new-item selection.
        let (working, newSettings) = promoted(snapshot)
        switch makeSession(snapshot: working, now: now, calendar: calendar, ids: ids) {
        case .noEligibleWork(let reason):
            if let newSettings { try await store.saveSettings(newSettings) }
            return .noEligibleWork(reason)
        case .session(let session, let allowance):
            try await store.saveSession(session, allowance: allowance, settings: newSettings)
            return .started
        }
    }

    /// The card awaiting an answer, creating the next presentation if needed. Resuming returns the stored
    /// presentation with its reveal state.
    func currentStep() async throws -> CardStep {
        guard let session = try await store.loadActiveSession() else { throw ServiceError.noActiveSession }
        let snapshot = try await store.loadSnapshot(catalog: catalog)
        let now = clock.now()
        switch nextCard(
            session: session, snapshot: snapshot, now: now, calendar: calendarProvider.calendar(), ids: ids)
        {
        case .presentation(let presentation, let updated):
            if updated != session { try await store.saveSession(updated, allowance: nil, settings: nil) }
            return .card(try content(for: presentation, session: updated))
        case .sessionComplete(let finished):
            var settings: LearnerSettings?
            if finished.kind == .calibration {
                settings = calibrationOutcome(snapshot: snapshot, session: finished)
            }
            try await store.saveSession(finished, allowance: nil, settings: settings)
            return .finished(try await summary(for: finished))
        }
    }

    func reveal(presentationID: UUID) async throws -> CardContent {
        guard let session = try await store.loadActiveSession() else { throw ServiceError.noActiveSession }
        guard session.currentPresentationID == presentationID else {
            throw ServiceError.presentationNotCurrent
        }
        let revealed = try revealCurrentCard(session)
        if revealed != session { try await store.saveSession(revealed, allowance: nil, settings: nil) }
        guard let entryID = revealed.currentEntryID, let context = revealed.currentContext else {
            throw ServiceError.presentationNotCurrent
        }
        let presentation = Presentation(
            presentationID: presentationID, entryID: entryID, context: context,
            sequenceNumber: revealed.ratedCount + 1, presentationLimit: revealed.presentationLimit
        )
        return try content(for: presentation, session: revealed)
    }

    /// Idempotent: a second submission for the same presentation records nothing.
    func submitRating(presentationID: UUID, rating: Rating) async throws -> RatingReceipt {
        if try await store.event(forPresentationID: presentationID) != nil { return .alreadyRecorded }
        guard let session = try await store.loadActiveSession() else { throw ServiceError.noActiveSession }
        let snapshot = try await store.loadSnapshot(catalog: catalog)
        let transition = try proposeRating(
            session: session, snapshot: snapshot, presentationID: presentationID, rating: rating,
            eventID: ids.newID(), now: clock.now(), calendar: calendarProvider.calendar()
        )
        switch try await store.commit(transition) {
        case .committed:
            log.debug("Rating committed")
            return .committed
        case .alreadyCommitted:
            return .alreadyRecorded
        }
    }

    /// Clears every stored learning record, including an active session, and returns the app to onboarding.
    func startOver() async throws {
        try await store.resetAll()
        log.debug("Learning progress cleared")
    }

    /// Ends the session. Completed reviews are kept and the current card stays unrated.
    func endActiveSession() async throws -> SessionSummary? {
        guard let session = try await store.loadActiveSession() else { return nil }
        if session.kind == .calibration {
            try await skipCalibration()
            guard let finished = try await store.loadSession(id: session.id) else { return nil }
            return try await summary(for: finished)
        }
        let ended = endSession(session, at: clock.now())
        try await store.saveSession(ended, allowance: nil, settings: nil)
        return try await summary(for: ended)
    }

    func summary(forSessionID id: UUID) async throws -> SessionSummary? {
        guard let session = try await store.loadSession(id: id) else { return nil }
        return try await summary(for: session)
    }

    // MARK: Helpers

    /// Applies a pending band promotion to the snapshot. Returns the settings to persist when one applies.
    private func promoted(_ snapshot: LearningSnapshot) -> (
        snapshot: LearningSnapshot, settings: LearnerSettings?
    ) {
        guard snapshot.settings.onboardingComplete,
            case .nextBand(let band, let baseline) = evaluateBandProgress(snapshot: snapshot)
        else { return (snapshot, nil) }
        var working = snapshot
        working.settings.activeBand = band
        working.settings.bandEntryBaselineEventID = baseline
        return (working, working.settings)
    }

    private func calibrationOutcome(snapshot: LearningSnapshot, session: SessionState) -> LearnerSettings {
        let result = evaluateCalibration(
            firstRatings: calibrationFirstRatings(events: snapshot.events), manifest: catalog.manifest
        )
        var settings = snapshot.settings
        settings.onboardingComplete = true
        settings.activeBand = result.startingBand
        settings.calibration = CalibrationProgress(status: .completed, sessionID: session.id)
        settings.bandEntryBaselineEventID =
            snapshot.events.sorted(by: ReviewEvent.isOrderedBefore).last?.eventID
        return settings
    }

    private func content(for presentation: Presentation, session: SessionState) throws -> CardContent {
        guard let entry = catalog.entry(presentation.entryID) else {
            throw SessionTransitionError.unknownEntry(entryID: presentation.entryID)
        }
        let counter: String
        if session.kind == .calibration {
            let first =
                session.latestNonRetryRatingByEntry.count + (presentation.context == .calibration ? 1 : 0)
            counter =
                "\(min(first, LearningRules.calibrationCardCount)) of \(LearningRules.calibrationCardCount)"
        } else {
            counter = "\(presentation.sequenceNumber) of up to \(presentation.presentationLimit)"
        }
        return CardContent(
            presentationID: presentation.presentationID, entry: entry, context: presentation.context,
            isRevealed: session.revealState == .revealed, kind: session.kind, counterText: counter
        )
    }

    private func summary(for session: SessionState) async throws -> SessionSummary {
        let events = try await store.events(forSessionID: session.id)
        var counts: [Rating: Int] = [:]
        for event in events { counts[event.rating, default: 0] += 1 }
        let snapshot = try await store.loadSnapshot(catalog: catalog)
        let eligible =
            snapshot.settings.onboardingComplete
            && evaluateEligibility(
                snapshot: promoted(snapshot).snapshot, now: clock.now(), calendar: calendarProvider.calendar()
            ).isEligible
        return SessionSummary(
            kind: session.kind,
            uniqueItems: Set(events.map(\.entryID)).count,
            newlyIntroduced: Set(events.filter { $0.context == .new }.map(\.entryID)).count,
            ratingCounts: counts,
            canPractiseMore: eligible,
            endedEarly: session.status == .ended
        )
    }
}
