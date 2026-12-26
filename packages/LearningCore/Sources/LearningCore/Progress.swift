import Foundation

public struct Progress: Sendable, Equatable {
    /// Entries with a learning state. Retired and orphaned entries are excluded.
    public var introduced: Int
    /// Entries currently satisfying the Established condition (interval >= 21 days and streak >= 3).
    public var established: Int
    /// Active entries due now.
    public var due: Int
    public var eligibility: SessionEligibility
}

public func calculateProgress(snapshot: LearningSnapshot, now: Date, calendar: LocalCalendar) -> Progress {
    let counted = snapshot.states.values.filter { snapshot.catalog.isActive($0.entryID) }
    return Progress(
        introduced: counted.count,
        established: counted.filter(\.isEstablished).count,
        due: dueEntryIDs(snapshot: snapshot, now: now).count,
        eligibility: evaluateEligibility(snapshot: snapshot, now: now, calendar: calendar)
    )
}

// MARK: - Band progression

public struct BandEvidence: Sendable, Equatable {
    public var currentBand: Int
    public var introducedInBand: Int
    public var establishedInBand: Int
    /// Scheduled-review events for current-band items since the baseline, newest 30 at most.
    public var windowCount: Int
    public var windowKnewItCount: Int
    public var windowSpan: TimeInterval

    public var meetsIntroduced: Bool { introducedInBand >= LearningRules.promotionMinIntroduced }
    public var meetsEstablished: Bool { establishedInBand >= LearningRules.promotionMinEstablished }
    public var meetsWindowSize: Bool { windowCount >= LearningRules.promotionWindow }
    public var meetsKnewItShare: Bool {
        windowCount >= LearningRules.promotionWindow
            && windowKnewItCount * 100 >= LearningRules.promotionMinKnewItPercent * windowCount
    }
    public var meetsSpan: Bool {
        windowSpan >= TimeInterval(LearningRules.promotionMinSpanDays) * SchedulerV1.secondsPerDay
    }
    public var meetsAll: Bool {
        meetsIntroduced && meetsEstablished && meetsWindowSize && meetsKnewItShare && meetsSpan
    }
}

public enum BandProgressResult: Sendable, Equatable {
    case unchanged(BandEvidence)
    /// Promote by one band. `baselineEventID` is the latest committed event, the new progression baseline.
    case nextBand(Int, baselineEventID: UUID?)
}

/// Promotion needs every requirement (architecture.md §6). Poor recall never demotes; due reviews and
/// the backlog rule take precedence over new items.
public func evaluateBandProgress(snapshot: LearningSnapshot) -> BandProgressResult {
    let evidence = bandEvidence(snapshot: snapshot)
    guard evidence.currentBand < LearningRules.maxBand, evidence.meetsAll else { return .unchanged(evidence) }
    let latest = snapshot.events.sorted(by: ReviewEvent.isOrderedBefore).last?.eventID
    return .nextBand(evidence.currentBand + 1, baselineEventID: latest)
}

/// The evidence for the active band's promotion requirements, regardless of whether they are met.
public func bandEvidence(snapshot: LearningSnapshot) -> BandEvidence {
    let band = snapshot.settings.activeBand
    let inBand = snapshot.states.values.filter {
        snapshot.catalog.entry($0.entryID)?.band == band && snapshot.catalog.isActive($0.entryID)
    }

    let ordered = snapshot.events.sorted(by: ReviewEvent.isOrderedBefore)
    var sinceBaseline = ordered[...]
    if let baseline = snapshot.settings.bandEntryBaselineEventID,
        let index = ordered.firstIndex(where: { $0.eventID == baseline })
    {
        sinceBaseline = ordered[(index + 1)...]
    }
    let window =
        sinceBaseline
        .filter { $0.context == .scheduled && snapshot.catalog.entry($0.entryID)?.band == band }
        .suffix(LearningRules.promotionWindow)

    let span: TimeInterval
    if let first = window.first, let last = window.last {
        span = last.reviewedAt.timeIntervalSince(first.reviewedAt)
    } else {
        span = 0
    }
    return BandEvidence(
        currentBand: band,
        introducedInBand: inBand.count,
        establishedInBand: inBand.filter(\.isEstablished).count,
        windowCount: window.count,
        windowKnewItCount: window.filter { $0.rating == .knewIt }.count,
        windowSpan: span
    )
}

// MARK: - Calibration

public struct CalibrationResult: Sendable, Equatable {
    public var startingBand: Int
    public var ratedPerBand: [Int: Int]
    public var knewItPerBand: [Int: Int]
}

/// First rating of each calibration card, from events in the calibration context (retries ignored).
public func calibrationFirstRatings(events: [ReviewEvent]) -> [String: Rating] {
    var first: [String: Rating] = [:]
    for event in events.sorted(by: ReviewEvent.isOrderedBefore) where event.context == .calibration {
        if first[event.entryID] == nil { first[event.entryID] = event.rating }
    }
    return first
}

/// Starting band from calibration (product.md §4). Skipped or incomplete bands don't qualify.
/// A band qualifies when all four of its cards were rated and at least three were Knew it
/// (Already know counts as Knew it, ADR 0001).
public func evaluateCalibration(firstRatings: [String: Rating], manifest: VocabularyManifest)
    -> CalibrationResult
{
    var rated: [Int: Int] = [:]
    var knew: [Int: Int] = [:]
    for band in LearningRules.minBand...LearningRules.maxBand {
        let cardIDs = manifest.calibrationIDsByBand[String(band)] ?? []
        let ratings = cardIDs.compactMap { firstRatings[$0] }
        rated[band] = ratings.count
        knew[band] = ratings.filter(\.countsAsKnewIt).count
    }
    func qualifies(_ band: Int) -> Bool {
        (rated[band] ?? 0) >= LearningRules.calibrationCardsPerBand
            && (knew[band] ?? 0) >= LearningRules.calibrationQualifyingKnewIt
    }
    let startingBand: Int
    if qualifies(1) && qualifies(2) {
        startingBand = 3
    } else if qualifies(1) {
        startingBand = 2
    } else {
        startingBand = 1
    }
    return CalibrationResult(startingBand: startingBand, ratedPerBand: rated, knewItPerBand: knew)
}
