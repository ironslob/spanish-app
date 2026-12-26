import Foundation
import Testing

@testable import LearningCore

@Suite("Session new-item allowance")
struct SessionAllowanceTests {
    @Test("Unlimited sessions in one local day: each session introduces up to five new items")
    func unlimitedSessionsPerDay() {
        var sim = Sim()
        let first = sim.runSession(at: instant("2027-01-04T09:00:00Z")) { _ in .knewIt }
        #expect(first.map(\.entryID) == ["e1-01", "e1-02", "e1-03", "e1-04", "e1-05"])

        let second = sim.runSession(at: instant("2027-01-04T12:00:00Z")) { _ in .knewIt }
        #expect(second.map(\.entryID) == ["e1-06", "e1-07", "e1-08", "e1-09", "e1-10"])

        let third = sim.runSession(at: instant("2027-01-04T20:00:00Z")) { _ in .knewIt }
        #expect(third.map(\.entryID) == ["e1-11", "e1-12", "e1-13", "e1-14", "e1-15"])

        let dayRecord = sim.snapshot.allowances["2027-01-04"]
        #expect(Set(dayRecord?.introducedEntryIDs ?? []).count == 15)
        #expect(sim.snapshot.states.count == 15)
    }

    @Test("Poor recall never lowers the per-session limit or blocks another session")
    func poorRecallDoesNotBlockPractice() {
        var sim = Sim()
        // Twelve consecutive Forgot ratings (0% Knew it): practice remains available with up to 5 new items.
        for index in 0..<12 {
            let id = String(format: "e1-%02d", index + 1)
            sim.snapshot.states[id] = makeState(id, interval: 1, streak: 0, due: t0.addingTimeInterval(day))
            sim.snapshot.events.append(
                makeEvent(
                    id: index + 1, entry: id, at: t0.addingTimeInterval(TimeInterval(index) * 60),
                    rating: .forgot, context: .scheduled))
        }
        #expect(
            evaluateEligibility(snapshot: sim.snapshot, now: t0.addingTimeInterval(3600), calendar: utc)
                == .eligible(dueCount: 0, newAvailable: 5))
        let events = sim.runSession(at: t0.addingTimeInterval(3600)) { _ in .knewIt }
        #expect(events.filter { $0.context == .new }.count == 5)
    }

    @Test("An existing stored daily allowance with zero ceiling or five items does not block practice")
    func storedDailyAllowanceDoesNotBlock() {
        var sim = Sim()
        sim.snapshot.allowances["2027-01-04"] = DailyAllowance(
            localDayKey: "2027-01-04", timezoneIdentifier: "UTC", allowanceCeiling: 0,
            introducedEntryIDs: ["e1-01", "e1-02", "e1-03", "e1-04", "e1-05"]
        )
        #expect(
            evaluateEligibility(snapshot: sim.snapshot, now: t0, calendar: utc)
                == .eligible(dueCount: 0, newAvailable: 5))
        let events = sim.runSession(at: t0) { _ in .knewIt }
        #expect(events.filter { $0.context == .new }.count == 5)
    }

    @Test("Retries and calibration events do not count towards the session new-item limit")
    func retriesAndCalibrationExcludedFromSessionLimit() {
        let session = SessionState(
            id: UUID(uuidString: "30000000-0000-0000-0000-000000000001")!,
            kind: .practice, startedAt: t0,
            presentationLimit: LearningRules.sessionPresentationLimit, pendingEntryIDs: []
        )
        let events = [
            makeEvent(id: 1, entry: "e1-01", at: t0, rating: .forgot, context: .new, session: 1),
            makeEvent(
                id: 2, entry: "e1-01", at: t0.addingTimeInterval(60), rating: .knewIt, context: .retry,
                session: 1),
            makeEvent(
                id: 3, entry: "e1-02", at: t0.addingTimeInterval(120), rating: .knewIt, context: .calibration,
                session: 1),
            makeEvent(
                id: 4, entry: "e1-03", at: t0.addingTimeInterval(180), rating: .knewIt, context: .new,
                session: 2),
        ]
        #expect(newItemsIntroducedInSession(sessionID: session.id, events: events) == 1)
        var snapshot = LearningSnapshot(
            catalog: makeCatalog(), settings: LearnerSettings(onboardingComplete: true))
        snapshot.events = events
        #expect(remainingSessionNewItemAllowance(session: session, snapshot: snapshot) == 4)
    }

    @Test("newAvailable caps at the remaining unseen count when fewer than five remain")
    func fewerThanFiveUnseen() {
        var snapshot = LearningSnapshot(
            catalog: makeCatalog(perBand: 7), settings: LearnerSettings(onboardingComplete: true))
        for index in 1...5 {
            let id = String(format: "e1-%02d", index)
            snapshot.states[id] = makeState(id, due: t0.addingTimeInterval(3 * day))
        }
        #expect(
            evaluateEligibility(snapshot: snapshot, now: t0, calendar: utc)
                == .eligible(dueCount: 0, newAvailable: 2))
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

    @Test("A fresh learner gets five new words in rank order, and can start another session the same day")
    func firstSessionIntroducesFiveWordsAndAllowsAnother() {
        var sim = Sim()
        let events = sim.runSession(at: t0) { _ in .knewIt }
        #expect(events.map(\.entryID) == ["e1-01", "e1-02", "e1-03", "e1-04", "e1-05"])
        #expect(events.allSatisfy { $0.context == .new })
        #expect(sim.session?.status == .completed)

        let second = sim.runSession(at: t0.addingTimeInterval(3600)) { _ in .knewIt }
        #expect(second.map(\.entryID) == ["e1-06", "e1-07", "e1-08", "e1-09", "e1-10"])
        let introduced = Set(sim.snapshot.events.filter { $0.context == .new }.map(\.entryID))
        #expect(introduced.count == 10)
    }

    @Test("No eligible work only when all unlocked items are introduced and nothing is due")
    func noWorkWhenAllUnlockedIntroduced() {
        var sim = Sim(catalog: makeCatalog(perBand: 5))
        sim.runSession(at: t0) { _ in .knewIt }
        let result = makeSession(
            snapshot: sim.snapshot, now: t0.addingTimeInterval(7200), calendar: utc, ids: sim.ids)
        #expect(result == .noEligibleWork(.allAvailableIntroduced(moreLocked: true)))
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

    @Test("Due reviews appear ahead of new items in a later session")
    func reviewsAheadOfNewItems() {
        var sim = Sim()
        sim.runSession(at: t0) { _ in .knewIt }
        // Three days later the five are due again, followed by up to five new items.
        let later = t0.addingTimeInterval(3 * day + 60)
        let events = sim.runSession(at: later) { _ in .knewIt }
        #expect(events.prefix(5).allSatisfy { $0.context == .scheduled })
        #expect(events.filter { $0.context == .new }.count == 5)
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
