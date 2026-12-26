import LearningCore
import XCTest

@testable import VocabularyApp

final class LearningServiceTests: XCTestCase {
    // MARK: Transaction

    func testOneCommitWritesEventStateAllowanceAndSessionTogether() async throws {
        let harness = try await makeHarness()
        let started = try await harness.service.startPractice()
        XCTAssertEqual(started, .started)
        let presentationID = try await harness.rateCurrent(.knewIt)

        let snapshot = try await harness.snapshot()
        let session = try await harness.store.loadActiveSession()
        XCTAssertEqual(snapshot.events.count, 1)
        XCTAssertEqual(snapshot.events.first?.presentationID, presentationID)
        XCTAssertEqual(snapshot.events.first?.context, .new)
        XCTAssertEqual(snapshot.states.count, 1)
        XCTAssertEqual(snapshot.states.values.first?.intervalDays, 3)
        XCTAssertEqual(snapshot.allowances.values.first?.introducedEntryIDs.count, 1)
        XCTAssertEqual(session?.ratedCount, 1)
        XCTAssertNil(session?.currentPresentationID, "the rated card is no longer pending")
    }

    func testSequentialDuplicateSubmissionsGiveExactlyOneEvent() async throws {
        let harness = try await makeHarness()
        try await harness.service.startPractice()
        guard case .card(let card) = try await harness.service.currentStep() else {
            return XCTFail("no card")
        }
        _ = try await harness.service.reveal(presentationID: card.presentationID)
        let first = try await harness.service.submitRating(
            presentationID: card.presentationID, rating: .knewIt)
        let second = try await harness.service.submitRating(
            presentationID: card.presentationID, rating: .forgot)
        XCTAssertEqual(first, .committed)
        XCTAssertEqual(second, .alreadyRecorded)
        let snapshot = try await harness.snapshot()
        XCTAssertEqual(snapshot.events.count, 1)
        XCTAssertEqual(
            snapshot.events.first?.rating, .knewIt,
            "the first rating wins; the duplicate must not overwrite it")
        XCTAssertEqual(snapshot.allowances.values.first?.introducedEntryIDs.count, 1)
    }

    func testConcurrentDuplicateSubmissionsGiveExactlyOneEvent() async throws {
        let harness = try await makeHarness()
        try await harness.service.startPractice()
        guard case .card(let card) = try await harness.service.currentStep() else {
            return XCTFail("no card")
        }
        _ = try await harness.service.reveal(presentationID: card.presentationID)

        let service = harness.service
        let receipts = await withTaskGroup(of: RatingReceipt?.self) { group in
            for _ in 0..<12 {
                group.addTask {
                    try? await service.submitRating(presentationID: card.presentationID, rating: .knewIt)
                }
            }
            var results: [RatingReceipt?] = []
            for await receipt in group { results.append(receipt) }
            return results
        }
        XCTAssertEqual(receipts.filter { $0 == .committed }.count, 1)
        XCTAssertEqual(receipts.filter { $0 == .alreadyRecorded }.count, 11)
        let snapshot = try await harness.snapshot()
        XCTAssertEqual(snapshot.events.count, 1)
        XCTAssertEqual(snapshot.allowances.values.first?.introducedEntryIDs.count, 1)
    }

    func testSaveFailurePersistsNothingAndRetryCommitsOnce() async throws {
        let harness = try await makeHarness()
        try await harness.service.startPractice()
        guard case .card(let card) = try await harness.service.currentStep() else {
            return XCTFail("no card")
        }
        _ = try await harness.service.reveal(presentationID: card.presentationID)
        let sessionBefore = try await harness.store.loadActiveSession()

        harness.store.faults.failNext()
        do {
            _ = try await harness.service.submitRating(presentationID: card.presentationID, rating: .knewIt)
            XCTFail("the injected failure should surface")
        } catch {
            guard case PersistenceError.saveFailed = error else {
                return XCTFail("expected saveFailed, got \(error)")
            }
        }
        var snapshot = try await harness.snapshot()
        XCTAssertTrue(snapshot.events.isEmpty)
        XCTAssertTrue(snapshot.states.isEmpty)
        XCTAssertTrue(
            snapshot.allowances.values.allSatisfy { $0.introducedEntryIDs.isEmpty },
            "a failed commit consumes no allowance")
        let sessionAfterFailure = try await harness.store.loadActiveSession()
        XCTAssertEqual(sessionAfterFailure, sessionBefore, "the same unanswered card is still pending")

        let retry = try await harness.service.submitRating(
            presentationID: card.presentationID, rating: .knewIt)
        XCTAssertEqual(retry, .committed)
        let repeated = try await harness.service.submitRating(
            presentationID: card.presentationID, rating: .knewIt)
        XCTAssertEqual(repeated, .alreadyRecorded)
        snapshot = try await harness.snapshot()
        XCTAssertEqual(snapshot.events.count, 1)
        XCTAssertEqual(
            snapshot.allowances.values.first?.introducedEntryIDs.count, 1, "allowance is consumed once")
    }

    // MARK: Session lifecycle

    func testEndSessionKeepsCompletedReviewsAndLeavesTheCurrentCardUnrated() async throws {
        let harness = try await makeHarness()
        try await harness.service.startPractice()
        try await harness.rateCurrent(.knewIt)
        try await harness.rateCurrent(.struggled)
        guard case .card(let shown) = try await harness.service.currentStep() else {
            return XCTFail("no card")
        }
        _ = try await harness.service.reveal(presentationID: shown.presentationID)

        let summary = try await harness.service.endActiveSession()
        XCTAssertEqual(summary?.uniqueItems, 2)
        XCTAssertEqual(summary?.endedEarly, true)
        let snapshot = try await harness.snapshot()
        XCTAssertEqual(snapshot.events.count, 2)
        XCTAssertNil(snapshot.states[shown.entry.id], "the unanswered card was not rated")
        XCTAssertFalse(snapshot.allowances.values.contains { $0.introducedEntryIDs.contains(shown.entry.id) })
        let active = try await harness.store.loadActiveSession()
        XCTAssertNil(active)
    }

    func testResumeShowsTheSameUnansweredCardInTheSameRevealState() async throws {
        let first = try await makeHarness()
        try await first.service.startPractice()
        try await first.rateCurrent(.knewIt)
        guard case .card(let shown) = try await first.service.currentStep() else { return XCTFail("no card") }
        _ = try await first.service.reveal(presentationID: shown.presentationID)

        let second = try await first.relaunch()
        let started = try await second.service.startPractice()
        XCTAssertEqual(started, .resumed, "one active session only")
        guard case .card(let resumed) = try await second.service.currentStep() else {
            return XCTFail("no card")
        }
        XCTAssertEqual(resumed.presentationID, shown.presentationID)
        XCTAssertEqual(resumed.entry.id, shown.entry.id)
        XCTAssertTrue(resumed.isRevealed)

        _ = try await second.service.submitRating(presentationID: resumed.presentationID, rating: .knewIt)
        let snapshot = try await second.snapshot()
        XCTAssertEqual(snapshot.events.count, 2)
        XCTAssertEqual(Set(snapshot.events.map(\.presentationID)).count, 2)
    }

    func testNothingIsRatedByRevealingWaitingOrRelaunching() async throws {
        let first = try await makeHarness()
        try await first.service.startPractice()
        guard case .card(let shown) = try await first.service.currentStep() else { return XCTFail("no card") }
        _ = try await first.service.reveal(presentationID: shown.presentationID)
        first.clock.advance(3 * 3600)
        let second = try await first.relaunch()
        _ = try await second.service.currentStep()
        let snapshot = try await second.snapshot()
        XCTAssertTrue(snapshot.events.isEmpty)
        XCTAssertTrue(snapshot.states.isEmpty)
    }

    func testRatingBeforeRevealIsRejectedAndWritesNothing() async throws {
        let harness = try await makeHarness()
        try await harness.service.startPractice()
        guard case .card(let card) = try await harness.service.currentStep() else {
            return XCTFail("no card")
        }
        do {
            _ = try await harness.service.submitRating(presentationID: card.presentationID, rating: .knewIt)
            XCTFail("rating before reveal must be rejected")
        } catch {
            XCTAssertEqual(error as? SessionTransitionError, .answerNotRevealed)
        }
        let snapshot = try await harness.snapshot()
        XCTAssertTrue(snapshot.events.isEmpty)
    }

    func testSessionCompletesAfterTheNewWordCapAndSummaryCountsUniqueItems() async throws {
        let harness = try await makeHarness()
        try await harness.service.startPractice()
        var finished: SessionSummary?
        for _ in 0..<40 {
            let step = try await harness.service.currentStep()
            guard case .card(let card) = step else {
                if case .finished(let summary) = step { finished = summary }
                break
            }
            _ = try await harness.service.reveal(presentationID: card.presentationID)
            _ = try await harness.service.submitRating(presentationID: card.presentationID, rating: .knewIt)
            harness.clock.advance(5)
        }
        XCTAssertEqual(finished?.uniqueItems, 5)
        XCTAssertEqual(finished?.newlyIntroduced, 5)
        XCTAssertEqual(finished?.ratingCounts[.knewIt], 5)
        XCTAssertEqual(finished?.canPractiseMore, true)
    }

    // MARK: Home states

    func testHomeStates() async throws {
        let harness = try await makeHarness(onboarded: false)
        var home = try await harness.service.home()
        XCTAssertEqual(home.phase, .needsOnboarding)

        try await harness.service.chooseBeginner()
        home = try await harness.service.home()
        XCTAssertEqual(home.phase, .ready(.eligible(dueCount: 0, newAvailable: 5)))
        XCTAssertEqual(home.introduced, 0)

        try await harness.service.startPractice()
        home = try await harness.service.home()
        XCTAssertEqual(home.phase, .activeSession(.practice))

        for _ in 0..<5 {
            try await harness.rateCurrent(.knewIt)
            harness.clock.advance(5)
        }
        _ = try await harness.service.currentStep()
        home = try await harness.service.home()
        XCTAssertEqual(home.phase, .ready(.eligible(dueCount: 0, newAvailable: 5)))
        XCTAssertEqual(home.introduced, 5)
        XCTAssertEqual(home.due, 0)

        let second = try await harness.service.startPractice()
        XCTAssertEqual(second, .started)
        for _ in 0..<5 {
            try await harness.rateCurrent(.knewIt)
            harness.clock.advance(5)
        }
        _ = try await harness.service.currentStep()
        home = try await harness.service.home()
        XCTAssertEqual(home.introduced, 10)
        XCTAssertEqual(home.phase, .ready(.eligible(dueCount: 0, newAvailable: 5)))

        harness.clock.advance(3 * 86_400 + 60)
        home = try await harness.service.home()
        XCTAssertEqual(home.due, 10)
        XCTAssertEqual(home.phase, .ready(.eligible(dueCount: 10, newAvailable: 5)))
    }

    // MARK: Onboarding and calibration

    func testBeginnerStartsAtBandOneWithNoCalibration() async throws {
        let harness = try await makeHarness(onboarded: false)
        try await harness.service.chooseBeginner()
        let snapshot = try await harness.snapshot()
        XCTAssertTrue(snapshot.settings.onboardingComplete)
        XCTAssertEqual(snapshot.settings.activeBand, 1)
        XCTAssertTrue(snapshot.events.isEmpty)
    }

    func testCalibrationRatesTwelveCardsAndChoosesTheStartingBand() async throws {
        let harness = try await makeHarness(onboarded: false)
        try await harness.service.startCalibration()
        var home = try await harness.service.home()
        XCTAssertEqual(home.phase, .activeSession(.calibration))

        var cards = 0
        var summary: SessionSummary?
        while true {
            let step = try await harness.service.currentStep()
            guard case .card(let card) = step else {
                if case .finished(let done) = step { summary = done }
                break
            }
            cards += 1
            XCTAssertEqual(card.context, .calibration)
            let rating: Rating = cards == 1 ? .alreadyKnow : .knewIt
            if rating != .alreadyKnow {
                _ = try await harness.service.reveal(presentationID: card.presentationID)
            }
            _ = try await harness.service.submitRating(presentationID: card.presentationID, rating: rating)
            harness.clock.advance(5)
        }
        XCTAssertEqual(cards, 12)
        XCTAssertEqual(summary?.kind, .calibration)

        let snapshot = try await harness.snapshot()
        XCTAssertTrue(snapshot.settings.onboardingComplete)
        XCTAssertEqual(snapshot.settings.activeBand, 3)
        XCTAssertEqual(snapshot.settings.calibration.status, .completed)
        XCTAssertEqual(
            snapshot.states.count, 12,
            "every rated calibration item has a schedule, and nothing else is marked known")
        XCTAssertTrue(snapshot.allowances.isEmpty, "calibration consumes no daily allowance")
        home = try await harness.service.home()
        XCTAssertEqual(home.introduced, 12)
    }

    func testSkipCalibrationKeepsRatingsAndStartsAtBandOne() async throws {
        let harness = try await makeHarness(onboarded: false)
        try await harness.service.startCalibration()
        for _ in 0..<5 { try await harness.rateCurrent(.knewIt) }
        try await harness.service.skipCalibration()

        let snapshot = try await harness.snapshot()
        XCTAssertEqual(snapshot.events.count, 5)
        XCTAssertEqual(snapshot.states.count, 5, "only the rated calibration cards receive a schedule")
        XCTAssertTrue(snapshot.settings.onboardingComplete)
        XCTAssertEqual(snapshot.settings.activeBand, 1)
        XCTAssertEqual(snapshot.settings.calibration.status, .skipped)
        let home = try await harness.service.home()
        XCTAssertEqual(home.phase, .ready(.eligible(dueCount: 0, newAvailable: 5)))
    }

    func testCalibrationCanStartAtBandOne() async throws {
        try await assertCalibrationStart(band1KnewIt: 2, band2KnewIt: 4, expectedBand: 1)
    }

    func testCalibrationCanStartAtBandTwo() async throws {
        try await assertCalibrationStart(band1KnewIt: 3, band2KnewIt: 2, expectedBand: 2)
    }

    /// Rates calibration by card identity. The first `knewIt` first-ratings in bands 1 and 2 are Knew it;
    /// the rest of those bands are Don't know (stored as Forgot). Band 3 is always Knew it and must not
    /// change the result. The check ends after the 12 sample cards, with no retries.
    private func assertCalibrationStart(band1KnewIt: Int, band2KnewIt: Int, expectedBand: Int) async throws {
        let harness = try await makeHarness(onboarded: false)
        try await harness.service.startCalibration()
        var firstRatings = 0
        var knewByBand: [Int: Int] = [:]
        var seenByBand: [Int: Int] = [:]
        while true {
            guard case .card(let card) = try await harness.service.currentStep() else { break }
            firstRatings += 1
            if firstRatings > 12 { return XCTFail("calibration continued past 12 cards") }
            XCTAssertEqual(card.context, .calibration)
            let band = card.entry.band
            let seen = seenByBand[band, default: 0]
            seenByBand[band] = seen + 1
            let target = band == 1 ? band1KnewIt : band == 2 ? band2KnewIt : 4
            let rating: Rating = seen < target ? .knewIt : .forgot
            if rating == .knewIt { knewByBand[band, default: 0] += 1 }
            _ = try await harness.service.reveal(presentationID: card.presentationID)
            _ = try await harness.service.submitRating(presentationID: card.presentationID, rating: rating)
            harness.clock.advance(5)
        }
        XCTAssertEqual(firstRatings, 12)
        let snapshot = try await harness.snapshot()
        XCTAssertEqual(snapshot.settings.activeBand, expectedBand)
        XCTAssertEqual(snapshot.states.count, 12, "unsampled items stay unseen")
        XCTAssertTrue(snapshot.allowances.isEmpty)
        XCTAssertEqual(knewByBand[3], 4, "band-3 cards were all Knew it and still must not change the result")
        XCTAssertFalse(snapshot.events.contains { $0.context == .retry })
    }

    func testCalibrationEndsAfterTwelveUnknownCards() async throws {
        let harness = try await makeHarness(onboarded: false)
        try await harness.service.startCalibration()
        var cards = 0
        while true {
            guard case .card(let card) = try await harness.service.currentStep() else { break }
            cards += 1
            if cards > 12 { return XCTFail("calibration continued past 12 cards") }
            XCTAssertEqual(card.context, .calibration)
            XCTAssertEqual(card.counterText, "\(cards) of 12")
            _ = try await harness.service.reveal(presentationID: card.presentationID)
            _ = try await harness.service.submitRating(presentationID: card.presentationID, rating: .forgot)
            harness.clock.advance(5)
        }
        XCTAssertEqual(cards, 12)
        let snapshot = try await harness.snapshot()
        XCTAssertEqual(snapshot.events.count, 12)
        XCTAssertFalse(snapshot.events.contains { $0.context == .retry })
        XCTAssertEqual(snapshot.settings.calibration.status, .completed)
        XCTAssertEqual(snapshot.settings.activeBand, 1)
    }

    func testStartOverClearsProgressAndReturnsToOnboarding() async throws {
        let harness = try await makeHarness()
        try await harness.service.startPractice()
        try await harness.rateCurrent(.knewIt)
        try await harness.rateCurrent(.forgot)

        try await harness.service.startOver()
        let snapshot = try await harness.snapshot()
        XCTAssertTrue(snapshot.events.isEmpty)
        XCTAssertTrue(snapshot.states.isEmpty)
        XCTAssertTrue(snapshot.allowances.isEmpty)
        XCTAssertEqual(snapshot.settings, LearnerSettings())
        let active = try await harness.store.loadActiveSession()
        XCTAssertNil(active)
        let home = try await harness.service.home()
        XCTAssertEqual(home.phase, .needsOnboarding)
        XCTAssertEqual(home.introduced, 0)
        XCTAssertEqual(home.due, 0)

        try await harness.service.chooseBeginner()
        let started = try await harness.service.startPractice()
        XCTAssertEqual(started, .started)
        let after = try await harness.snapshot()
        XCTAssertTrue(after.settings.onboardingComplete)
        XCTAssertEqual(after.settings.activeBand, 1)
        XCTAssertTrue(after.events.isEmpty, "a fresh start can practise again the same day")
    }

    func testInterruptedCalibrationResumes() async throws {
        let first = try await makeHarness(onboarded: false)
        try await first.service.startCalibration()
        try await first.rateCurrent(.knewIt)
        let second = try await first.relaunch()
        let home = try await second.service.home()
        XCTAssertEqual(home.phase, .activeSession(.calibration))
        guard case .card(let card) = try await second.service.currentStep() else { return XCTFail("no card") }
        XCTAssertEqual(card.counterText, "2 of 12")
    }
}
