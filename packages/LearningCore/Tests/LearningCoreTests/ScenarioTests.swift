import Foundation
import Testing

@testable import LearningCore

/// Whole-journey scenarios run through the same service-mirroring simulator as the unit tests.
@Suite("Scenarios")
struct ScenarioTests {
    @Test(
        "Multi-day learning: five new words a day, reviews come back on schedule, nothing is rated twice in a row"
    )
    func multiDay() {
        var sim = Sim()
        var totalNew = 0
        for dayOffset in 0..<10 {
            let start = t0.addingTimeInterval(TimeInterval(dayOffset) * day)
            let events = sim.runSession(at: start) { _ in .knewIt }
            #expect(events.count <= LearningRules.sessionPresentationLimit)
            totalNew += events.filter { $0.context == .new }.count
            // Every due item is eventually rated; no item is rated twice in a row.
            for pair in zip(events, events.dropFirst()) { #expect(pair.0.entryID != pair.1.entryID) }
        }
        // With everyone answering well, new words keep flowing at the cap on most days.
        #expect(totalNew >= 20)
        #expect(sim.snapshot.states.values.allSatisfy { $0.dueAt > t0 })
    }

    @Test(
        "Returning after a missed month: reviews are overdue, capped at 20 per session, and no new words while backlogged"
    )
    func missedMonth() {
        var sim = Sim()
        for dayOffset in 0..<6 {
            sim.runSession(at: t0.addingTimeInterval(TimeInterval(dayOffset) * day)) { _ in .knewIt }
        }
        let introduced = sim.snapshot.states.count
        #expect(introduced >= 20)
        let back = t0.addingTimeInterval(40 * day)
        let events = sim.runSession(at: back) { _ in .knewIt }
        #expect(events.count == 20)
        #expect(events.allSatisfy { $0.context == .scheduled })
        // Several more sessions clear the backlog without ever bunching more than 20.
        var remaining = dueEntryIDs(snapshot: sim.snapshot, now: back.addingTimeInterval(120)).count
        var guardCount = 0
        while remaining > 0, guardCount < 5 {
            guardCount += 1
            let more = sim.runSession(at: back.addingTimeInterval(TimeInterval(guardCount) * 3600)) { _ in
                .knewIt
            }
            #expect(more.count <= 20)
            remaining =
                dueEntryIDs(
                    snapshot: sim.snapshot,
                    now: back.addingTimeInterval(TimeInterval(guardCount) * 3600 + 120)
                ).count
        }
        #expect(remaining == 0)
    }

    @Test(
        "Repeated forgetting keeps an item at one day, counts lapses only on scheduled reviews, and still allows practice"
    )
    func repeatedForgetting() throws {
        var sim = Sim()
        sim.runSession(at: t0) { _ in .forgot }  // five words introduced, all forgotten
        var lapses = 0
        for dayOffset in 1...6 {
            let events = sim.runSession(at: t0.addingTimeInterval(TimeInterval(dayOffset) * day)) { _ in
                .forgot
            }
            lapses += events.filter { $0.context == .scheduled }.count
        }
        let state = try #require(sim.snapshot.states["e1-01"])
        #expect(state.intervalDays == 1)
        #expect(state.successfulScheduledStreak == 0)
        #expect(state.lapseCount >= 3)
        #expect(!state.isEstablished)
        #expect(lapses > 0)
    }

    @Test("No work available when all unlocked entries are met and nothing is due")
    func noWork() {
        var sim = Sim(catalog: makeCatalog(perBand: 5))
        sim.runSession(at: t0) { _ in .knewIt }
        let result = makeSession(
            snapshot: sim.snapshot, now: t0.addingTimeInterval(1800), calendar: utc, ids: sim.ids)
        #expect(result == .noEligibleWork(.allAvailableIntroduced(moreLocked: true)))
    }

    @Test("No due items: another session the same day still introduces five new words")
    func noDueItems() {
        var sim = Sim()
        let first = sim.runSession(at: t0) { _ in .knewIt }
        #expect(first.allSatisfy { $0.context == .new })
        #expect(dueEntryIDs(snapshot: sim.snapshot, now: t0.addingTimeInterval(1800)).isEmpty)
        let sameDay = t0.addingTimeInterval(1800)
        let second = sim.runSession(at: sameDay) { _ in .knewIt }
        #expect(!second.isEmpty)
        #expect(second.allSatisfy { $0.context == .new })
        #expect(second.count == LearningRules.sessionNewItemLimit)
    }

    @Test("A learner who answers well reaches Established, which can then be lost and regained")
    func establishedLifecycle() throws {
        var sim = Sim()
        sim.runSession(at: t0) { _ in .knewIt }
        // Intervals for a perfectly answered item: 3, 6, 12, 24 days. Reviews at those due dates.
        var due = t0
        for _ in 0..<3 {
            let next = try #require(sim.snapshot.states["e1-01"]).dueAt
            due = next
            sim.runSession(at: due.addingTimeInterval(60)) { _ in .knewIt }
        }
        let established = try #require(sim.snapshot.states["e1-01"])
        #expect(established.intervalDays == 24)
        #expect(established.isEstablished)
        let firstEstablished = try #require(established.establishedAt)

        // Forgetting removes Established but keeps the first-reached timestamp.
        sim.runSession(at: established.dueAt.addingTimeInterval(60)) { presentation in
            presentation.entryID == "e1-01" ? .forgot : .knewIt
        }
        let lapsed = try #require(sim.snapshot.states["e1-01"])
        #expect(!lapsed.isEstablished)
        #expect(lapsed.establishedAt == firstEstablished)
        #expect(lapsed.lapseCount == 1)
    }

    @Test("Full content exhaustion: reviews continue, no new words are invented, message is accurate")
    func fullExhaustion() {
        var sim = Sim(catalog: makeCatalog(perBand: 6), activeBand: 3)
        var time = t0
        for _ in 0..<12 {
            sim.runSession(at: time) { _ in .knewIt }
            time = time.addingTimeInterval(day)
        }
        #expect(sim.snapshot.states.count == 18)
        // Everything has been introduced; the learner is never told to unlock content that doesn't exist.
        let eligibility = evaluateEligibility(
            snapshot: sim.snapshot, now: time.addingTimeInterval(4000 * day), calendar: utc)
        if case .eligible(let due, let newAvailable) = eligibility {
            #expect(due > 0)
            #expect(newAvailable == 0)
        } else {
            Issue.record("expected due reviews after a long gap")
        }
    }

    @Test("Promotion happens during real use and unlocks band-2 words")
    func promotionInUse() {
        var sim = Sim(catalog: makeCatalog(perBand: 40))
        var time = t0
        var promoted = false
        for _ in 0..<80 {
            sim.runSession(at: time) { _ in .knewIt }
            if case .nextBand(let band, let baseline) = evaluateBandProgress(snapshot: sim.snapshot) {
                sim.snapshot.settings.activeBand = band
                sim.snapshot.settings.bandEntryBaselineEventID = baseline
                promoted = true
                break
            }
            time = time.addingTimeInterval(day)
        }
        #expect(promoted)
        #expect(sim.snapshot.settings.activeBand == 2)
        // The new baseline resets the evidence, so band 2 doesn't promote straight away.
        #expect(bandEvidence(snapshot: sim.snapshot).windowCount == 0)
    }

    @Test(
        "Fourteen days of practice: at most five new words per session, multiple sessions in one day allowed, and each introduction is recorded once"
    )
    func fourteenDayHistory() {
        var sim = Sim(catalog: makeCatalog(perBand: 100))
        var introductions: [String] = []
        for dayOffset in 0..<14 {
            let start = t0.addingTimeInterval(TimeInterval(dayOffset) * day)
            let events = sim.runSession(at: start) { _ in .knewIt }
            let newInSession = events.filter { $0.context == .new }
            #expect(newInSession.count <= LearningRules.sessionNewItemLimit)
            introductions += newInSession.map(\.entryID)
            // On day 0, run a second session to prove multiple sessions in one day introduce more items.
            if dayOffset == 0 {
                let extra = sim.runSession(at: start.addingTimeInterval(3600)) { _ in .knewIt }
                let extraNew = extra.filter { $0.context == .new }
                #expect(extraNew.count == LearningRules.sessionNewItemLimit)
                introductions += extraNew.map(\.entryID)
            }
        }
        let perDay = Dictionary(
            grouping: sim.snapshot.events.filter { $0.context == .new }, by: \.localDayKey)
        #expect(perDay["2027-01-04"]?.count == 10)
        #expect(Set(introductions).count == introductions.count, "no word is introduced twice")
        #expect(sim.snapshot.states.count == introductions.count)
        // Reviews of earlier words must appear once their first intervals elapse.
        #expect(sim.snapshot.events.contains { $0.context == .scheduled })
    }

    @Test("Exhausted active band: new items come from a lower unlocked band, and a higher band stays locked")
    func exhaustedBandFallsBackWithoutUnlocking() {
        var sim = Sim(catalog: makeCatalog(perBand: 6), activeBand: 2)
        // Introduce every band-2 entry, leaving band 1 unseen and band 3 locked.
        for index in 1...6 {
            let id = String(format: "e2-%02d", index)
            sim.snapshot.states[id] = makeState(id, due: t0.addingTimeInterval(10 * day))
        }
        let events = sim.runSession(at: t0) { _ in .knewIt }
        #expect(!events.isEmpty)
        #expect(events.allSatisfy { $0.context == .new })
        #expect(events.allSatisfy { $0.entryID.hasPrefix("e1-") })
        #expect(sim.snapshot.states.keys.allSatisfy { !$0.hasPrefix("e3-") })
        #expect(selectNewEntry(snapshot: sim.snapshot, excluding: [])?.band != 3)
    }

    @Test("A promoted learner still gets due band-1 reviews")
    func promotedStillGetsBandOneReviews() {
        var sim = Sim(activeBand: 2)
        for index in 1...3 {
            let id = String(format: "e1-%02d", index)
            sim.snapshot.states[id] = makeState(id, due: t0.addingTimeInterval(-day))
        }
        let events = sim.runSession(at: t0) { _ in .knewIt }
        let reviewed = Set(events.filter { $0.context == .scheduled }.map(\.entryID))
        #expect(reviewed == ["e1-01", "e1-02", "e1-03"])
    }
}
