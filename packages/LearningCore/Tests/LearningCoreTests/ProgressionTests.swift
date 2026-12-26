import Foundation
import Testing

@testable import LearningCore

@Suite("Progress counters")
struct ProgressCounterTests {
    @Test("Introduced, Established and due counts; Established follows the derived rule after a lapse")
    func counters() throws {
        let now = instant("2027-03-01T10:00:00Z")
        var snapshot = LearningSnapshot(
            catalog: makeCatalog(), settings: LearnerSettings(onboardingComplete: true))
        snapshot.states["e1-01"] = makeState(
            "e1-01", interval: 24, streak: 4, due: now.addingTimeInterval(day))
        snapshot.states["e1-02"] = makeState(
            "e1-02", interval: 6, streak: 2, due: now.addingTimeInterval(-day))
        snapshot.states["e1-03"] = makeState(
            "e1-03", interval: 21, streak: 2, due: now.addingTimeInterval(5 * day))
        var progress = calculateProgress(snapshot: snapshot, now: now, calendar: utc)
        #expect(progress.introduced == 3)
        #expect(progress.established == 1)
        #expect(progress.due == 1)

        // Forgot on the established item resets its interval and removes Established.
        snapshot.states["e1-01"] = try schedule(
            entryID: "e1-01", state: snapshot.states["e1-01"], rating: .forgot, context: .scheduled, now: now
        ).state
        progress = calculateProgress(snapshot: snapshot, now: now, calendar: utc)
        #expect(progress.established == 0)
        #expect(snapshot.states["e1-01"]?.intervalDays == 1)
    }

    @Test("Nothing due with allowance remaining is eligible (new words allowed)")
    func nothingDueButNewAllowed() {
        let snapshot = LearningSnapshot(
            catalog: makeCatalog(), settings: LearnerSettings(onboardingComplete: true))
        #expect(
            evaluateEligibility(snapshot: snapshot, now: t0, calendar: utc)
                == .eligible(dueCount: 0, newAvailable: 5))
    }

    @Test("Nothing due with prior daily records still allows a new session while unseen items remain")
    func priorDailyRecordsStillEligible() {
        var snapshot = LearningSnapshot(
            catalog: makeCatalog(), settings: LearnerSettings(onboardingComplete: true))
        snapshot.allowances["2027-01-04"] = DailyAllowance(
            localDayKey: "2027-01-04", timezoneIdentifier: "UTC", allowanceCeiling: 5,
            introducedEntryIDs: ["e1-01", "e1-02", "e1-03", "e1-04", "e1-05"]
        )
        #expect(
            evaluateEligibility(snapshot: snapshot, now: t0, calendar: utc)
                == .eligible(dueCount: 0, newAvailable: 5))
    }

    @Test("All available words introduced: accurate message, with locked content flagged")
    func exhaustedBand() {
        var snapshot = LearningSnapshot(
            catalog: makeCatalog(), settings: LearnerSettings(onboardingComplete: true, activeBand: 1))
        for index in 1...20 {
            let id = String(format: "e1-%02d", index)
            snapshot.states[id] = makeState(id, due: t0.addingTimeInterval(10 * day))
        }
        #expect(
            evaluateEligibility(snapshot: snapshot, now: t0, calendar: utc)
                == .none(.allAvailableIntroduced(moreLocked: true)))
    }

    @Test("Full content exhaustion: nothing locked, due reviews still work")
    func fullExhaustion() {
        var snapshot = LearningSnapshot(
            catalog: makeCatalog(perBand: 2),
            settings: LearnerSettings(onboardingComplete: true, activeBand: 3))
        for band in 1...3 {
            for index in 1...2 {
                let id = String(format: "e%d-%02d", band, index)
                snapshot.states[id] = makeState(id, due: t0.addingTimeInterval(10 * day))
            }
        }
        #expect(
            evaluateEligibility(snapshot: snapshot, now: t0, calendar: utc)
                == .none(.allAvailableIntroduced(moreLocked: false)))
        // Ten days later the reviews are due and practice is possible; nothing is invented.
        let later = t0.addingTimeInterval(10 * day + 1)
        #expect(
            evaluateEligibility(snapshot: snapshot, now: later, calendar: utc)
                == .eligible(dueCount: 6, newAvailable: 0))
    }
}

@Suite("Calibration")
struct CalibrationTests {
    private let manifest = makeCatalog().manifest

    private func ratings(band1: [Rating], band2: [Rating], band3: [Rating] = []) -> [String: Rating] {
        var result: [String: Rating] = [:]
        for (band, list) in [(1, band1), (2, band2), (3, band3)] {
            for (index, rating) in list.enumerated() {
                result[String(format: "e%d-%02d", band, index + 1)] = rating
            }
        }
        return result
    }

    @Test("Band 3 needs three of four Knew it in both band 1 and band 2")
    func startsAtBandThree() {
        let result = evaluateCalibration(
            firstRatings: ratings(
                band1: [.knewIt, .knewIt, .knewIt, .forgot],
                band2: [.knewIt, .alreadyKnow, .knewIt, .struggled]),
            manifest: manifest
        )
        #expect(result.startingBand == 3)
    }

    @Test("Band 2 when only band 1 qualifies")
    func startsAtBandTwo() {
        let result = evaluateCalibration(
            firstRatings: ratings(
                band1: [.knewIt, .knewIt, .knewIt, .knewIt], band2: [.knewIt, .knewIt, .struggled, .forgot]),
            manifest: manifest
        )
        #expect(result.startingBand == 2)
    }

    @Test("Band 1 when band 1 has only two of four")
    func startsAtBandOne() {
        let result = evaluateCalibration(
            firstRatings: ratings(
                band1: [.knewIt, .knewIt, .struggled, .forgot], band2: [.knewIt, .knewIt, .knewIt, .knewIt]),
            manifest: manifest
        )
        #expect(result.startingBand == 1)
    }

    @Test("Incomplete bands do not qualify")
    func incompleteBandsDoNotQualify() {
        // Band 1 has three Knew it but only three cards rated.
        let partial = evaluateCalibration(
            firstRatings: ratings(
                band1: [.knewIt, .knewIt, .knewIt], band2: [.knewIt, .knewIt, .knewIt, .knewIt]),
            manifest: manifest
        )
        #expect(partial.startingBand == 1)
        // Band 2 incomplete: band 1 qualifies, band 2 does not, so start at band 2 at most.
        let secondIncomplete = evaluateCalibration(
            firstRatings: ratings(
                band1: [.knewIt, .knewIt, .knewIt, .knewIt], band2: [.knewIt, .knewIt, .knewIt]),
            manifest: manifest
        )
        #expect(secondIncomplete.startingBand == 2)
    }

    @Test("Band-3 cards never change the result")
    func bandThreeCardsIgnored() {
        let strong = evaluateCalibration(
            firstRatings: ratings(
                band1: [.knewIt, .knewIt, .struggled, .forgot], band2: [],
                band3: [.knewIt, .knewIt, .knewIt, .knewIt]),
            manifest: manifest
        )
        #expect(strong.startingBand == 1)
    }

    @Test("Only first ratings count; retries are ignored")
    func firstRatingsOnly() {
        let events = [
            makeEvent(id: 1, entry: "e1-01", at: t0, rating: .forgot, context: .calibration),
            makeEvent(id: 2, entry: "e1-01", at: t0.addingTimeInterval(60), rating: .knewIt, context: .retry),
            makeEvent(
                id: 3, entry: "e1-02", at: t0.addingTimeInterval(90), rating: .alreadyKnow,
                context: .calibration),
        ]
        let first = calibrationFirstRatings(events: events)
        #expect(first["e1-01"] == .forgot)
        #expect(first["e1-02"] == .alreadyKnow)
    }

    @Test("A full calibration session rates 12 cards, applies normal schedules and consumes no allowance")
    func calibrationSessionEndToEnd() throws {
        let catalog = makeCatalog()
        var sim = Sim(catalog: catalog)
        sim.snapshot.settings.onboardingComplete = false
        sim.session = makeCalibrationSession(catalog: catalog, now: t0, ids: sim.ids)
        #expect(sim.session?.pendingEntryIDs.count == 12)
        var time = t0
        // First card: Already know (before reveal). Others: Knew it.
        var index = 0
        while let event = sim.rateNext(
            at: time,
            { _ in
                index += 1
                return index == 1 ? .alreadyKnow : .knewIt
            })
        {
            #expect(event.context == .calibration)
            time = time.addingTimeInterval(10)
        }
        #expect(sim.session?.status == .completed)
        // Every rated item has a schedule; nothing else is marked known.
        #expect(sim.snapshot.states.count == 12)
        #expect(sim.snapshot.allowances.isEmpty)  // calibration consumes no allowance
        #expect(sim.snapshot.states["e1-01"]?.intervalDays == 3)
        #expect(sim.snapshot.states["e1-01"]?.lastRating == .alreadyKnow)
        let result = evaluateCalibration(
            firstRatings: calibrationFirstRatings(events: sim.snapshot.events), manifest: catalog.manifest)
        #expect(result.startingBand == 3)
        // Calibrated items are not introduced as new again.
        #expect(selectNewEntry(snapshot: sim.snapshot, excluding: [])?.id == "e1-05")
    }

    @Test("Calibration cards ordered easier to harder: bands 1, 2, 3")
    func calibrationOrder() {
        let session = makeCalibrationSession(catalog: makeCatalog(), now: t0, ids: SequentialIDs())
        #expect(session?.pendingEntryIDs.first == "e1-01")
        #expect(session?.pendingEntryIDs.last == "e3-04")
    }

    @Test("A miss during calibration does not retry the word, and the check still ends after 12 cards")
    func calibrationMissDoesNotRetry() {
        let catalog = makeCatalog()
        var sim = Sim(catalog: catalog)
        sim.session = makeCalibrationSession(catalog: catalog, now: t0, ids: sim.ids)
        var time = t0
        var first = true
        var events: [ReviewEvent] = []
        while let event = sim.rateNext(
            at: time,
            { _ in
                defer { first = false }
                return first ? .forgot : .knewIt
            })
        {
            events.append(event)
            time = time.addingTimeInterval(10)
        }
        #expect(events.count == 12)
        #expect(events.allSatisfy { $0.context == .calibration })
        #expect(sim.session?.status == .completed)
        #expect(calibrationFirstRatings(events: events)["e1-01"] == .forgot)
        #expect(sim.snapshot.states["e1-01"]?.intervalDays == 1)
    }

    @Test("Marking every calibration card unknown still ends after the 12 sample cards")
    func calibrationAllUnknownEndsAtTwelve() {
        let catalog = makeCatalog()
        var sim = Sim(catalog: catalog)
        sim.session = makeCalibrationSession(catalog: catalog, now: t0, ids: sim.ids)
        var time = t0
        var events: [ReviewEvent] = []
        while let event = sim.rateNext(at: time, { _ in .forgot }) {
            events.append(event)
            time = time.addingTimeInterval(10)
        }
        #expect(events.count == 12)
        #expect(events.allSatisfy { $0.context == .calibration && $0.rating == .forgot })
        #expect(sim.session?.status == .completed)
        #expect(sim.snapshot.states.count == 12)
    }

    @Test("An older calibration session drops leftover retries and shows the remaining sample cards")
    func calibrationIgnoresLeftoverRetries() throws {
        let catalog = makeCatalog()
        var sim = Sim(catalog: catalog)
        sim.session = makeCalibrationSession(catalog: catalog, now: t0, ids: sim.ids)
        #expect(sim.rateNext(at: t0) { _ in .knewIt } != nil)
        var session = try #require(sim.session)
        // Older builds requested a retry after a calibration miss and raised the session limit to 36.
        session.presentationLimit = 36
        session.retryEligibilityByEntry["e1-01"] = RetryRequest(
            requestOrder: 1, eligibleAfterRatedCount: 1)
        sim.session = session
        var time = t0.addingTimeInterval(10)
        var events: [ReviewEvent] = []
        while let event = sim.rateNext(at: time, { _ in .knewIt }) {
            events.append(event)
            time = time.addingTimeInterval(10)
        }
        #expect(events.count == 11)
        #expect(events.allSatisfy { $0.context == .calibration })
        #expect(sim.session?.status == .completed)
        #expect(sim.snapshot.states.count == 12)
    }
}

@Suite("Band progression")
struct BandProgressionTests {
    /// Builds a snapshot at band 1 that meets every promotion requirement, then lets tests break one.
    private func qualifying() -> LearningSnapshot {
        var snapshot = LearningSnapshot(
            catalog: makeCatalog(perBand: 40),
            settings: LearnerSettings(onboardingComplete: true, activeBand: 1))
        let base = instant("2027-02-01T10:00:00Z")
        for index in 1...30 {
            let id = String(format: "e1-%02d", index)
            // 20 of the 30 are Established.
            snapshot.states[id] = makeState(
                id, interval: index <= 20 ? 30 : 6, streak: index <= 20 ? 4 : 2,
                due: base.addingTimeInterval(30 * day)
            )
        }
        // 30 scheduled-review events over 8 days, 24 of them Knew it.
        for index in 0..<30 {
            snapshot.events.append(
                makeEvent(
                    id: index + 1, entry: String(format: "e1-%02d", index % 30 + 1),
                    at: base.addingTimeInterval(TimeInterval(index) * (8 * day / 29)),
                    rating: index < 24 ? .knewIt : .forgot, context: .scheduled
                )
            )
        }
        return snapshot
    }

    @Test("Promotes exactly when every requirement is met")
    func promotes() {
        let snapshot = qualifying()
        guard case .nextBand(let band, let baseline) = evaluateBandProgress(snapshot: snapshot) else {
            Issue.record("expected promotion: \(evaluateBandProgress(snapshot: snapshot))"); return
        }
        #expect(band == 2)
        #expect(baseline == snapshot.events.sorted(by: ReviewEvent.isOrderedBefore).last?.eventID)
    }

    @Test("29 introduced entries is not enough")
    func tooFewIntroduced() {
        var snapshot = qualifying()
        snapshot.states["e1-30"] = nil
        #expect(evaluateBandProgress(snapshot: snapshot) == .unchanged(bandEvidence(snapshot: snapshot)))
        #expect(!bandEvidence(snapshot: snapshot).meetsIntroduced)
    }

    @Test("19 Established entries is not enough")
    func tooFewEstablished() {
        var snapshot = qualifying()
        snapshot.states["e1-20"] = makeState("e1-20", interval: 6, streak: 2, due: t0)
        let evidence = bandEvidence(snapshot: snapshot)
        #expect(evidence.establishedInBand == 19)
        #expect(!evidence.meetsEstablished)
        #expect(evaluateBandProgress(snapshot: snapshot) == .unchanged(evidence))
    }

    @Test("23 of 30 Knew it is below 80%")
    func tooFewKnewIt() {
        var snapshot = qualifying()
        snapshot.events[23].rating = .forgot  // 23 Knew it
        let evidence = bandEvidence(snapshot: snapshot)
        #expect(evidence.windowKnewItCount == 23)
        #expect(!evidence.meetsKnewItShare)
        #expect(evaluateBandProgress(snapshot: snapshot) == .unchanged(evidence))
    }

    @Test("Exactly 24 of 30 Knew it passes the 80% boundary")
    func exactlyEightyPercent() {
        #expect(bandEvidence(snapshot: qualifying()).meetsKnewItShare)
    }

    @Test("Only 29 scheduled events is not enough")
    func tooFewEvents() {
        var snapshot = qualifying()
        snapshot.events.removeLast()
        let evidence = bandEvidence(snapshot: snapshot)
        #expect(evidence.windowCount == 29)
        #expect(!evidence.meetsWindowSize)
        #expect(evaluateBandProgress(snapshot: snapshot) == .unchanged(evidence))
    }

    @Test("A span of seven days minus one second is not enough; exactly seven days is")
    func spanBoundary() {
        var snapshot = qualifying()
        let first = snapshot.events.first!.reviewedAt
        for index in snapshot.events.indices {
            let fraction = TimeInterval(index) / 29
            snapshot.events[index].reviewedAt = first.addingTimeInterval(fraction * (7 * day - 1))
        }
        #expect(!bandEvidence(snapshot: snapshot).meetsSpan)
        #expect(evaluateBandProgress(snapshot: snapshot) == .unchanged(bandEvidence(snapshot: snapshot)))

        for index in snapshot.events.indices {
            let fraction = TimeInterval(index) / 29
            snapshot.events[index].reviewedAt = first.addingTimeInterval(fraction * (7 * day))
        }
        #expect(bandEvidence(snapshot: snapshot).meetsSpan)
        if case .unchanged = evaluateBandProgress(snapshot: snapshot) {
            Issue.record("expected promotion at exactly seven days")
        }
    }

    @Test("Retry, new and calibration events are excluded from the evidence window")
    func excludesOtherContexts() {
        var snapshot = qualifying()
        for index in 0..<10 { snapshot.events[index].context = index % 2 == 0 ? .retry : .new }
        let evidence = bandEvidence(snapshot: snapshot)
        #expect(evidence.windowCount == 20)
        #expect(!evidence.meetsWindowSize)
    }

    @Test("Events at or before the baseline are ignored")
    func baselineResets() {
        var snapshot = qualifying()
        let ordered = snapshot.events.sorted(by: ReviewEvent.isOrderedBefore)
        snapshot.settings.bandEntryBaselineEventID = ordered[9].eventID  // only 20 events follow
        let evidence = bandEvidence(snapshot: snapshot)
        #expect(evidence.windowCount == 20)
        #expect(evaluateBandProgress(snapshot: snapshot) == .unchanged(evidence))
    }

    @Test("Events for other bands do not count towards the current band")
    func otherBandEventsIgnored() {
        var snapshot = qualifying()
        snapshot.events = snapshot.events.map { event in
            var copy = event
            copy.entryID = String(format: "e2-%02d", Int(event.entryID.suffix(2))!)
            return copy
        }
        #expect(bandEvidence(snapshot: snapshot).windowCount == 0)
    }

    @Test("Band 3 never promotes further")
    func bandThreeIsTheCeiling() {
        var snapshot = qualifying()
        snapshot.settings.activeBand = 3
        for index in 1...30 {
            let id = String(format: "e3-%02d", index)
            snapshot.states[id] = makeState(id, interval: 30, streak: 4, due: t0.addingTimeInterval(30 * day))
        }
        snapshot.events = snapshot.events.map { event in
            var copy = event
            copy.entryID = String(format: "e3-%02d", Int(event.entryID.suffix(2))!)
            return copy
        }
        #expect(bandEvidence(snapshot: snapshot).meetsAll)
        if case .nextBand = evaluateBandProgress(snapshot: snapshot) {
            Issue.record("band 3 must not promote")
        }
    }
}

@Suite("New-item selection")
struct SelectionTests {
    @Test("Within a band: usefulness rank, then stable ID")
    func rankThenID() {
        var entries = makeCatalog().activeEntries
        // Give two entries the same rank in different bands to prove ties aren't an issue, and shuffle ranks.
        entries = entries.map { entry in
            var copy = entry
            if entry.id == "e1-05" { copy.usefulnessRank = 0 + 1; copy.id = "e1-05" }
            return copy
        }
        let catalog = ContentCatalog(
            manifest: makeCatalog().manifest, entries: entries.filter { $0.id != "e1-01" })
        let snapshot = LearningSnapshot(catalog: catalog, settings: LearnerSettings(onboardingComplete: true))
        // e1-05 now has rank 1; e1-02 ranks 2.
        #expect(selectNewEntry(snapshot: snapshot, excluding: [])?.id == "e1-05")
    }

    @Test("Every fifth new introduction comes from the lowest lower band that has unseen entries")
    func foundationalEveryFifth() {
        var sim = Sim(activeBand: 2)
        var chosen: [String] = []
        // Introduce 10 words across sessions; 5 per day.
        for dayOffset in 0..<2 {
            let start = t0.addingTimeInterval(TimeInterval(dayOffset) * day)
            let events = sim.runSession(at: start) { _ in .knewIt }
            chosen += events.filter { $0.context == .new }.map(\.entryID)
        }
        #expect(chosen.count >= 10)
        let bands = chosen.prefix(10).map { Int($0.dropFirst().prefix(1))! }
        // Introductions 5 and 10 (indexes 4 and 9) are band 1; the others band 2.
        for (index, band) in bands.enumerated() {
            #expect(
                band == ((index + 1) % 5 == 0 ? 1 : 2), "introduction \(index + 1) came from band \(band)")
        }
    }

    @Test("If the lower bands are exhausted the active band is used")
    func lowerBandsExhausted() {
        var snapshot = LearningSnapshot(
            catalog: makeCatalog(), settings: LearnerSettings(onboardingComplete: true, activeBand: 2))
        for index in 1...20 {
            snapshot.states[String(format: "e1-%02d", index)] = makeState(
                String(format: "e1-%02d", index), due: t0)
        }
        // 4 prior new introductions, so the next ordinal is 5.
        for index in 0..<4 {
            snapshot.events.append(
                makeEvent(id: index + 1, entry: "e2-0\(index + 1)", at: t0, rating: .knewIt, context: .new))
        }
        #expect(selectNewEntry(snapshot: snapshot, excluding: [])?.id == "e2-01")
    }

    @Test("If the active band is exhausted the lowest unlocked band with unseen entries is used")
    func activeBandExhausted() {
        var snapshot = LearningSnapshot(
            catalog: makeCatalog(), settings: LearnerSettings(onboardingComplete: true, activeBand: 2))
        for index in 1...20 {
            snapshot.states[String(format: "e2-%02d", index)] = makeState(
                String(format: "e2-%02d", index), due: t0)
        }
        #expect(selectNewEntry(snapshot: snapshot, excluding: [])?.id == "e1-01")
    }

    @Test("A higher band is never unlocked because content is missing")
    func neverUnlocksHigherBand() {
        var snapshot = LearningSnapshot(
            catalog: makeCatalog(), settings: LearnerSettings(onboardingComplete: true, activeBand: 1))
        for index in 1...20 {
            snapshot.states[String(format: "e1-%02d", index)] = makeState(
                String(format: "e1-%02d", index), due: t0)
        }
        #expect(selectNewEntry(snapshot: snapshot, excluding: [])?.id == nil)
    }

    @Test("Retired entries are never selected")
    func retiredNeverSelected() {
        var entries = makeCatalog().activeEntries
        entries[0].isRetired = true
        let catalog = ContentCatalog(manifest: makeCatalog().manifest, entries: entries)
        let snapshot = LearningSnapshot(catalog: catalog, settings: LearnerSettings(onboardingComplete: true))
        #expect(selectNewEntry(snapshot: snapshot, excluding: [])?.id == "e1-02")
    }
}
