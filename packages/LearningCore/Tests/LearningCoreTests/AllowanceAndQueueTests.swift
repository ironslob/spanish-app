import Foundation
import Testing

@testable import LearningCore

@Suite("Daily allowance")
struct DailyAllowanceTests {
    private func events(knew: Int, total: Int, context: ReviewContext = .scheduled) -> [ReviewEvent] {
        (0..<total).map { index in
            makeEvent(
                id: index + 1,
                at: t0.addingTimeInterval(TimeInterval(index) * 60),
                rating: index < knew ? .knewIt : .forgot,
                context: context
            )
        }
    }

    @Test("Case 8: nine qualifying events keep the default ceiling")
    func nineEventsKeepDefault() {
        #expect(dailyCeiling(events: events(knew: 0, total: 9)) == 5)
    }

    @Test("Case 8: ten events at 50% set the ceiling to zero")
    func tenEventsAtFiftyPercent() {
        #expect(dailyCeiling(events: events(knew: 5, total: 10)) == 0)
    }

    struct Boundary: Sendable, CustomTestStringConvertible {
        var knew: Int
        var total: Int
        var expected: Int
        var testDescription: String { "\(knew)/\(total) -> \(expected)" }
    }

    static let boundaries: [Boundary] = [
        .init(knew: 5, total: 10, expected: 0),  // 0.50
        .init(knew: 11, total: 20, expected: 0),  // 0.55
        .init(knew: 6, total: 10, expected: 2),  // exactly 0.60
        .init(knew: 12, total: 20, expected: 2),  // exactly 0.60
        .init(knew: 7, total: 10, expected: 2),  // 0.70
        .init(knew: 15, total: 20, expected: 2),  // 0.75
        .init(knew: 8, total: 10, expected: 5),  // exactly 0.80
        .init(knew: 16, total: 20, expected: 5),  // exactly 0.80
        .init(knew: 10, total: 10, expected: 5),
        .init(knew: 0, total: 10, expected: 0),
    ]

    @Test("Exact boundary ratios 0.60 and 0.80", arguments: boundaries)
    func exactBoundaries(_ boundary: Boundary) {
        #expect(dailyCeiling(events: events(knew: boundary.knew, total: boundary.total)) == boundary.expected)
    }

    @Test("Just below 0.80 is the reduced ceiling")
    func justBelowEighty() {
        #expect(dailyCeiling(events: events(knew: 15, total: 19)) == 2)  // 0.789
        #expect(dailyCeiling(events: events(knew: 11, total: 19)) == 0)  // 0.578
    }

    @Test("Only the most recent 20 events count")
    func onlyLatestTwenty() {
        // 10 old failures followed by 20 successes: the failures fall outside the window.
        var all = events(knew: 0, total: 10)
        all += (0..<20).map {
            makeEvent(
                id: 100 + $0, at: t0.addingTimeInterval(day + TimeInterval($0)), rating: .knewIt,
                context: .scheduled)
        }
        #expect(dailyCeiling(events: all) == 5)
    }

    @Test("Retries and calibration events are excluded")
    func excludesRetryAndCalibration() {
        #expect(dailyCeiling(events: events(knew: 0, total: 12, context: .retry)) == 5)
        #expect(dailyCeiling(events: events(knew: 0, total: 12, context: .calibration)) == 5)
        #expect(dailyCeiling(events: events(knew: 0, total: 12, context: .new)) == 0)
    }

    @Test("Case 9: a new local day resets the allowance; the ceiling can only fall within a day")
    func newDayResetsAndCeilingOnlyFalls() {
        var sim = Sim()
        // Day 1: introduce 5 words.
        sim.runSession(at: instant("2027-01-04T09:00:00Z")) { _ in .knewIt }
        let day1 = sim.snapshot.allowances["2027-01-04"]
        #expect(day1?.introducedEntryIDs.count == 5)
        // Same day, later: nothing due and allowance used.
        let sameDay = sim.start(at: instant("2027-01-04T20:00:00Z"))
        #expect(!sameDay)
        // Next local day: allowance resets (items are not due for 3 days, so only new words).
        let nextDay = sim.start(at: instant("2027-01-05T09:00:00Z"))
        #expect(nextDay)
        #expect(sim.snapshot.allowances["2027-01-05"]?.introducedEntryIDs.isEmpty == true)
        #expect(sim.snapshot.allowances["2027-01-05"]?.allowanceCeiling == 5)

        // A stored ceiling is never raised within a day.
        var snapshot = sim.snapshot
        snapshot.allowances["2027-01-05"] = DailyAllowance(
            localDayKey: "2027-01-05", timezoneIdentifier: "UTC", allowanceCeiling: 2, introducedEntryIDs: []
        )
        let view = allowanceView(
            snapshot: snapshot, now: instant("2027-01-05T12:00:00Z"), calendar: utc, atSessionStart: true)
        #expect(view.ceiling == 2)
    }

    @Test("The local day follows the calendar, not UTC")
    func localDayBoundary() {
        // 23:30 UTC on 1 July is 00:30 on 2 July in London (BST).
        let instantValue = instant("2027-07-01T23:30:00Z")
        #expect(utc.dayKey(for: instantValue) == "2027-07-01")
        #expect(london.dayKey(for: instantValue) == "2027-07-02")
    }
}

@Suite("Queue and sessions")
struct QueueTests {
    @Test("Due items are ordered by dueAt then entryID")
    func dueOrdering() {
        let catalog = makeCatalog()
        let now = instant("2027-02-01T10:00:00Z")
        var snapshot = LearningSnapshot(catalog: catalog, settings: LearnerSettings(onboardingComplete: true))
        snapshot.states["e1-03"] = makeState("e1-03", due: now.addingTimeInterval(-2 * day))
        snapshot.states["e1-02"] = makeState("e1-02", due: now.addingTimeInterval(-1 * day))
        snapshot.states["e1-01"] = makeState("e1-01", due: now.addingTimeInterval(-1 * day))
        snapshot.states["e1-04"] = makeState("e1-04", due: now.addingTimeInterval(+1 * day))  // not yet due
        #expect(dueEntryIDs(snapshot: snapshot, now: now) == ["e1-03", "e1-01", "e1-02"])
    }

    @Test("Retired and orphaned entries never enter the queue")
    func retiredAndOrphaned() {
        let now = instant("2027-02-01T10:00:00Z")
        var entries = makeCatalog().activeEntries
        entries[0].isRetired = true  // e1-01
        let catalog = ContentCatalog(manifest: makeCatalog().manifest, entries: entries)
        var snapshot = LearningSnapshot(catalog: catalog, settings: LearnerSettings(onboardingComplete: true))
        snapshot.states["e1-01"] = makeState("e1-01", due: now.addingTimeInterval(-day))
        snapshot.states["gone-1"] = makeState("gone-1", due: now.addingTimeInterval(-day))
        snapshot.states["e1-02"] = makeState("e1-02", due: now.addingTimeInterval(-day))
        #expect(dueEntryIDs(snapshot: snapshot, now: now) == ["e1-02"])
        let progress = calculateProgress(snapshot: snapshot, now: now, calendar: utc)
        #expect(progress.introduced == 1)
        #expect(progress.due == 1)
    }

    @Test("A fresh learner gets new words up to the base cap, in rank order")
    func firstSessionIntroducesFiveWords() {
        var sim = Sim()
        let events = sim.runSession(at: t0) { _ in .knewIt }
        #expect(events.map(\.entryID) == ["e1-01", "e1-02", "e1-03", "e1-04", "e1-05"])
        #expect(events.allSatisfy { $0.context == .new })
        #expect(sim.session?.status == .completed)
    }

    @Test("The base cap holds across several sessions in the same local day")
    func capAcrossSessions() {
        var sim = Sim()
        sim.runSession(at: t0) { _ in .knewIt }
        let second = sim.start(at: t0.addingTimeInterval(3600))
        #expect(second == false)
        // Even forcing a second session after a retried failure can't introduce more than five.
        let introduced = Set(sim.snapshot.events.filter { $0.context == .new }.map(\.entryID))
        #expect(introduced.count == 5)
    }

    @Test("No eligible work with allowance used: reason is allowance")
    func noWorkAllowanceUsed() {
        var sim = Sim()
        sim.runSession(at: t0) { _ in .knewIt }
        let result = makeSession(
            snapshot: sim.snapshot, now: t0.addingTimeInterval(7200), calendar: utc, ids: sim.ids)
        #expect(result == .noEligibleWork(.allowanceUsedToday))
    }

    @Test("Case 6: 19 and 20 presentations never produce a 21st rating")
    func neverExceedsTwenty() {
        var sim = Sim()
        let now = t0.addingTimeInterval(30 * day)
        for band in 1...2 {  // 30 items due
            for index in 1...15 {
                let id = String(format: "e%d-%02d", band, index)
                sim.snapshot.states[id] = makeState(id, due: now.addingTimeInterval(-day))
            }
        }
        let started = sim.start(at: now)
        #expect(started)
        var count = 0
        var time = now
        while sim.rateNext(at: time, { _ in .knewIt }) != nil {
            count += 1
            time = time.addingTimeInterval(10)
            #expect(count <= 20)
        }
        #expect(count == 20)
        #expect(sim.session?.ratedCount == 20)
        #expect(sim.session?.status == .completed)
        // The remaining 10 stay due and carry forward.
        let remaining = dueEntryIDs(snapshot: sim.snapshot, now: now.addingTimeInterval(60))
        #expect(remaining.count == 10)
    }

    @Test("nextCard stops at 19 -> 20 and reports completion after the 20th rating")
    func limitBoundary() {
        var sim = Sim()
        let now = t0.addingTimeInterval(30 * day)
        for index in 1...20 {
            let id = String(format: "e1-%02d", index)
            sim.snapshot.states[id] = makeState(id, due: now.addingTimeInterval(-day))
        }
        sim.start(at: now)
        for _ in 0..<19 { sim.rateNext(at: now) { _ in .knewIt } }
        #expect(sim.session?.ratedCount == 19)
        let twentieth = sim.rateNext(at: now) { _ in .knewIt }
        let twentyFirst = sim.rateNext(at: now) { _ in .knewIt }
        #expect(twentieth != nil)
        #expect(twentyFirst == nil)
        #expect(sim.session?.ratedCount == 20)
    }

    @Test("Backlog: 21 due items give a session with zero new entries; 20 allow new ones")
    func backlogRule() {
        let now = t0.addingTimeInterval(30 * day)
        func sim(due count: Int) -> Sim {
            var sim = Sim()
            for index in 1...count {
                let band = index <= 20 ? 1 : 2
                let id = String(format: "e%d-%02d", band, index <= 20 ? index : index - 20)
                sim.snapshot.states[id] = makeState(id, due: now.addingTimeInterval(-day))
            }
            return sim
        }
        var twentyOne = sim(due: 21)
        let events21 = twentyOne.runSession(at: now) { _ in .knewIt }
        #expect(events21.count == 20)
        #expect(events21.allSatisfy { $0.context == .scheduled })
        #expect(!events21.contains { $0.context == .new })

        var twenty = sim(due: 20)
        // 20 due fills the session, so no room for new words in the same session...
        let events20 = twenty.runSession(at: now) { _ in .knewIt }
        #expect(events20.count == 20)
        // ...but 19 due leaves room, and new words are allowed (not a backlog).
        var nineteen = sim(due: 19)
        let events19 = nineteen.runSession(at: now) { _ in .knewIt }
        #expect(events19.filter { $0.context == .new }.count == 1)
    }

    @Test("Reaching the daily cap does not block due reviews")
    func capDoesNotBlockReviews() {
        var sim = Sim()
        sim.runSession(at: t0) { _ in .knewIt }  // five new words, allowance used
        // Three days later the five are due again and the new local day has its own allowance.
        let later = t0.addingTimeInterval(3 * day + 60)
        let events = sim.runSession(at: later) { _ in .knewIt }
        #expect(events.filter { $0.context == .scheduled }.count == 5)
    }
}

@Suite("Retries")
struct RetryTests {
    private func simWithForgot(of first: String = "e1-01") -> (Sim, Date) {
        var sim = Sim()
        sim.start(at: t0)
        let event = sim.rateNext(at: t0) { _ in .forgot }
        #expect(event?.entryID == first)
        return (sim, t0)
    }

    @Test("Never immediately repeats the same card")
    func noImmediateRepeat() {
        var sim = Sim()
        sim.start(at: t0)
        var previous: String?
        var time = t0
        while let event = sim.rateNext(at: time, { _ in .forgot }) {
            #expect(event.entryID != previous)
            previous = event.entryID
            time = time.addingTimeInterval(10)
        }
    }

    @Test("Case 7: with two intervening ratings the retry is ineligible, with three it is eligible")
    func retryEligibleAfterThreeOtherRatings() {
        var (sim, now) = simWithForgot()
        // Rate two other words.
        now = now.addingTimeInterval(10)
        sim.rateNext(at: now) { _ in .knewIt }
        sim.rateNext(at: now) { _ in .knewIt }
        guard let session = sim.session else { Issue.record("no session"); return }
        #expect(session.ratedCount == 3)
        #expect(session.retryEligibilityByEntry["e1-01"] != nil)
        // Next card must be a new word, not the retry.
        guard
            case .presentation(let afterTwo, _) = nextCard(
                session: session, snapshot: sim.snapshot, now: now, calendar: utc, ids: sim.ids)
        else {
            Issue.record("expected a presentation"); return
        }
        #expect(afterTwo.entryID != "e1-01")
        // Rate a third other word, then the retry is next.
        sim.rateNext(at: now) { _ in .knewIt }
        guard let updated = sim.session,
            case .presentation(let afterThree, _) = nextCard(
                session: updated, snapshot: sim.snapshot, now: now, calendar: utc, ids: sim.ids)
        else { Issue.record("expected a retry presentation"); return }
        #expect(afterThree.entryID == "e1-01")
        #expect(afterThree.context == .retry)
    }

    @Test("A retry that is rated Knew it resolves and leaves the long-term schedule unchanged")
    func retryResolves() {
        var (sim, now) = simWithForgot()
        let scheduled = sim.snapshot.states["e1-01"]!
        for _ in 0..<3 { now = now.addingTimeInterval(10); sim.rateNext(at: now) { _ in .knewIt } }
        now = now.addingTimeInterval(10)
        let retry = sim.rateNext(at: now) { _ in .knewIt }
        #expect(retry?.context == .retry)
        #expect(retry?.entryID == "e1-01")
        #expect(sim.snapshot.states["e1-01"]?.intervalDays == scheduled.intervalDays)
        #expect(sim.snapshot.states["e1-01"]?.dueAt == scheduled.dueAt)
        #expect(sim.session?.retryEligibilityByEntry["e1-01"] == nil)
    }

    @Test("At most two retries per item per session; an unresolved item stays due on its schedule")
    func retryCap() {
        var sim = Sim()
        sim.start(at: t0)
        var time = t0
        var events: [ReviewEvent] = []
        // Forget everything, always.
        while let event = sim.rateNext(at: time, { _ in .forgot }) {
            events.append(event)
            time = time.addingTimeInterval(10)
        }
        let retriesOfFirst = events.filter { $0.entryID == "e1-01" && $0.context == .retry }
        #expect(retriesOfFirst.count <= LearningRules.maxRetriesPerItem)
        #expect(sim.session?.retriesUsedByEntry["e1-01"] ?? 0 <= 2)
        // The item remains due exactly one day after its first rating (unchanged by retries).
        #expect(sim.snapshot.states["e1-01"]?.dueAt == t0.addingTimeInterval(day))
        #expect(sim.snapshot.states["e1-01"]?.intervalDays == 1)
        #expect(sim.snapshot.states["e1-01"]?.lapseCount == 0)
    }

    @Test("The session finishes rather than waiting for a retry to become eligible")
    func finishesWithoutWaiting() {
        var sim = Sim(catalog: makeCatalog(perBand: 1))  // one entry per band, band 1 only unlocked
        sim.start(at: t0)
        sim.rateNext(at: t0) { _ in .forgot }
        // Only one unlocked word exists and its retry is not eligible: the session completes.
        let next = sim.rateNext(at: t0.addingTimeInterval(10)) { _ in .knewIt }
        #expect(next == nil)
        #expect(sim.session?.status == .completed)
        #expect(sim.snapshot.states["e1-01"] != nil)
    }
}

@Suite("Rating transitions")
struct TransitionTests {
    private func presented(_ sim: inout Sim, reveal: Bool) -> (SessionState, Presentation) {
        sim.start(at: t0)
        guard
            case .presentation(let p, let updated) = nextCard(
                session: sim.session!, snapshot: sim.snapshot, now: t0, calendar: utc, ids: sim.ids)
        else {
            fatalError("no presentation")
        }
        sim.session = updated
        return (reveal ? try! revealCurrentCard(updated) : updated, p)
    }

    @Test("A rating before reveal is rejected")
    func gatedBeforeReveal() {
        var sim = Sim()
        let (session, p) = presented(&sim, reveal: false)
        #expect(throws: SessionTransitionError.answerNotRevealed) {
            try proposeRating(
                session: session, snapshot: sim.snapshot, presentationID: p.presentationID, rating: .knewIt,
                eventID: sim.ids.newID(), now: t0, calendar: utc)
        }
    }

    @Test("Already know is rejected outside calibration, even after reveal")
    func alreadyKnowOutsideCalibration() {
        var sim = Sim()
        let (session, p) = presented(&sim, reveal: true)
        #expect(throws: SessionTransitionError.ratingNotAllowed(rating: .alreadyKnow, context: .new)) {
            try proposeRating(
                session: session, snapshot: sim.snapshot, presentationID: p.presentationID,
                rating: .alreadyKnow, eventID: sim.ids.newID(), now: t0, calendar: utc)
        }
    }

    @Test("A stale presentation ID is rejected")
    func wrongPresentation() {
        var sim = Sim()
        let (session, _) = presented(&sim, reveal: true)
        let other = sim.ids.newID()
        #expect(throws: SessionTransitionError.unknownPresentation(other)) {
            try proposeRating(
                session: session, snapshot: sim.snapshot, presentationID: other, rating: .knewIt,
                eventID: sim.ids.newID(), now: t0, calendar: utc)
        }
    }

    @Test("Revealing is idempotent and the transition carries the event fields")
    func transitionFields() throws {
        var sim = Sim()
        let (session, p) = presented(&sim, reveal: true)
        let again = try revealCurrentCard(session)
        #expect(again == session)
        let transition = try proposeRating(
            session: session, snapshot: sim.snapshot, presentationID: p.presentationID, rating: .knewIt,
            eventID: sim.ids.newID(), now: t0, calendar: london)
        #expect(transition.event.presentationID == p.presentationID)
        #expect(transition.event.sessionID == session.id)
        #expect(transition.event.localDayKey == "2027-01-04")
        #expect(transition.event.timezoneIdentifier == "Europe/London")
        #expect(transition.event.priorIntervalDays == 0)
        #expect(transition.event.resultingIntervalDays == 3)
        #expect(transition.event.resultingDueAt == t0.addingTimeInterval(3 * day))
        #expect(transition.session.ratedCount == 1)
        #expect(transition.session.currentPresentationID == nil)
        #expect(transition.allowance?.introducedEntryIDs == [p.entryID])
    }

    @Test("Ending a session keeps completed ratings and leaves the current card unrated")
    func endSessionKeepsReviews() {
        var sim = Sim()
        sim.start(at: t0)
        sim.rateNext(at: t0) { _ in .knewIt }
        guard
            case .presentation(_, let shown) = nextCard(
                session: sim.session!, snapshot: sim.snapshot, now: t0, calendar: utc, ids: sim.ids)
        else {
            Issue.record("no card"); return
        }
        let ended = endSession(shown, at: t0.addingTimeInterval(5))
        #expect(ended.status == .ended)
        #expect(ended.ratedCount == 1)
        #expect(ended.currentPresentationID == nil)
        #expect(sim.snapshot.states.count == 1)
        // The unrated card consumed no allowance and is still unseen.
        #expect(sim.snapshot.states[shown.currentEntryID ?? ""] == nil)
        #expect(sim.snapshot.allowances["2027-01-04"]?.introducedEntryIDs.count == 1)
    }

    @Test("A resumed session returns the same unanswered presentation")
    func resumeReturnsSamePresentation() {
        var sim = Sim()
        sim.start(at: t0)
        guard
            case .presentation(let first, let updated) = nextCard(
                session: sim.session!, snapshot: sim.snapshot, now: t0, calendar: utc, ids: sim.ids)
        else {
            Issue.record("no card"); return
        }
        let revealed = try! revealCurrentCard(updated)
        guard
            case .presentation(let resumed, let resumedSession) = nextCard(
                session: revealed, snapshot: sim.snapshot, now: t0.addingTimeInterval(500), calendar: utc,
                ids: sim.ids)
        else {
            Issue.record("no card"); return
        }
        #expect(resumed.presentationID == first.presentationID)
        #expect(resumed.entryID == first.entryID)
        #expect(resumedSession.revealState == .revealed)
    }
}
