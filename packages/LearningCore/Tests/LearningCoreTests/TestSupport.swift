import Foundation

@testable import LearningCore

// MARK: - Deterministic dependencies

final class SequentialIDs: IDGenerating, @unchecked Sendable {
    private let lock = NSLock()
    private var counter = 0
    func newID() -> UUID {
        lock.lock()
        defer { lock.unlock() }
        counter += 1
        return UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", counter))!
    }
}

let utc = LocalCalendar(timeZoneIdentifier: "UTC")
let london = LocalCalendar(timeZoneIdentifier: "Europe/London")

/// Parses an ISO-8601 instant such as `2027-01-15T09:00:00Z`.
func instant(_ iso: String) -> Date {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime]
    guard let date = formatter.date(from: iso) else { fatalError("bad date \(iso)") }
    return date
}

let day: TimeInterval = 86_400
let t0 = instant("2027-01-04T09:00:00Z")  // a Monday

// MARK: - Synthetic content

func makeEntry(
    _ id: String,
    band: Int,
    rank: Int,
    lemma: String? = nil,
    pos: String = "verb",
    retired: Bool = false
) -> VocabularyEntry {
    VocabularyEntry(
        id: id,
        lemma: lemma ?? "lemma-\(id)",
        displaySpanish: pos == "noun" ? "el \(lemma ?? "lemma-\(id)")" : (lemma ?? "lemma-\(id)"),
        partOfSpeech: pos,
        englishPrimary: "meaning of \(id)",
        exampleSpanish: "Ejemplo \(id).",
        exampleEnglish: "Example \(id).",
        band: band,
        usefulnessRank: rank,
        provenance: "test",
        licence: "CC BY-SA 4.0",
        contentVersion: 1,
        isRetired: retired
    )
}

/// Three bands of `perBand` entries: ids `e1-01`, `e2-01`, … with rank equal to the index.
/// The first four entries of each band are the calibration cards.
func makeCatalog(perBand: Int = 20) -> ContentCatalog {
    var entries: [VocabularyEntry] = []
    var calibration: [String: [String]] = [:]
    for band in 1...3 {
        for index in 1...perBand {
            let id = String(format: "e%d-%02d", band, index)
            entries.append(makeEntry(id, band: band, rank: index))
            if index <= 4 { calibration[String(band), default: []].append(id) }
        }
    }
    let manifest = VocabularyManifest(
        schemaVersion: 1, contentVersion: 1, entryCount: entries.count, calibrationIDsByBand: calibration
    )
    return ContentCatalog(manifest: manifest, entries: entries)
}

func makeState(
    _ id: String,
    interval: Int = 3,
    streak: Int = 1,
    due: Date,
    lapses: Int = 0,
    introducedAt: Date = t0,
    establishedAt: Date? = nil
) -> LearningState {
    LearningState(
        entryID: id,
        introducedAt: introducedAt,
        lastReviewedAt: introducedAt,
        dueAt: due,
        intervalDays: interval,
        lifetimeRatings: 1,
        lapseCount: lapses,
        successfulScheduledStreak: streak,
        establishedAt: establishedAt,
        lastRating: .knewIt,
        schedulerVersion: 1
    )
}

func makeEvent(
    id: Int,
    entry: String = "e1-01",
    at: Date,
    rating: Rating,
    context: ReviewContext,
    session: Int = 1
) -> ReviewEvent {
    ReviewEvent(
        eventID: UUID(uuidString: String(format: "10000000-0000-0000-0000-%012d", id))!,
        presentationID: UUID(uuidString: String(format: "20000000-0000-0000-0000-%012d", id))!,
        sessionID: UUID(uuidString: String(format: "30000000-0000-0000-0000-%012d", session))!,
        entryID: entry,
        reviewedAt: at,
        localDayKey: utc.dayKey(for: at),
        timezoneIdentifier: "UTC",
        rating: rating,
        context: context,
        priorIntervalDays: 0,
        resultingIntervalDays: 1,
        resultingDueAt: at.addingTimeInterval(day),
        schedulerVersion: 1
    )
}

// MARK: - A tiny in-memory learner that mirrors what the application services do

struct Sim {
    var snapshot: LearningSnapshot
    var calendar: LocalCalendar
    let ids = SequentialIDs()
    var session: SessionState?
    private(set) var eventLog: [ReviewEvent] = []

    init(catalog: ContentCatalog = makeCatalog(), calendar: LocalCalendar = utc, activeBand: Int = 1) {
        self.snapshot = LearningSnapshot(
            catalog: catalog,
            settings: LearnerSettings(onboardingComplete: true, activeBand: activeBand)
        )
        self.calendar = calendar
    }

    /// Starts a practice session. Returns false when there is no eligible work.
    @discardableResult
    mutating func start(at now: Date) -> Bool {
        switch makeSession(snapshot: snapshot, now: now, calendar: calendar, ids: ids) {
        case .noEligibleWork:
            session = nil
            return false
        case .session(let new, let allowance):
            snapshot.allowances[allowance.localDayKey] = allowance
            session = new
            return true
        }
    }

    mutating func commit(_ transition: RatingTransition) {
        snapshot.events.append(transition.event)
        eventLog.append(transition.event)
        snapshot.states[transition.event.entryID] = transition.state
        if let allowance = transition.allowance { snapshot.allowances[allowance.localDayKey] = allowance }
        session = transition.session
    }

    /// Shows the next card, reveals it and rates it. Returns the event, or nil when the session is complete.
    @discardableResult
    mutating func rateNext(at now: Date, _ rating: (Presentation) -> Rating) -> ReviewEvent? {
        guard let current = session else { return nil }
        switch nextCard(session: current, snapshot: snapshot, now: now, calendar: calendar, ids: ids) {
        case .sessionComplete(let finished):
            session = finished
            return nil
        case .presentation(let presentation, let updated):
            var working = updated
            let chosen = rating(presentation)
            if chosen != .alreadyKnow { working = try! revealCurrentCard(working) }
            let transition = try! proposeRating(
                session: working, snapshot: snapshot, presentationID: presentation.presentationID,
                rating: chosen, eventID: ids.newID(), now: now, calendar: calendar
            )
            commit(transition)
            return transition.event
        }
    }

    /// Runs a whole session, advancing the clock by `step` seconds per rating.
    @discardableResult
    mutating func runSession(
        at start: Date,
        step: TimeInterval = 10,
        _ rating: (Presentation) -> Rating
    ) -> [ReviewEvent] {
        guard self.start(at: start) else { return [] }
        var events: [ReviewEvent] = []
        var now = start
        while let event = rateNext(at: now, rating) {
            events.append(event)
            now = now.addingTimeInterval(step)
        }
        return events
    }
}
