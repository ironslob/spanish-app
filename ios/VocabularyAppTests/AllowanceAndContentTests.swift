import LearningCore
import XCTest

@testable import VocabularyApp

/// Milestone 2 (M2-T08) and Milestone 3 (M3-T07) integration tests, run through the real services and stores.
final class AllowanceAndContentTests: XCTestCase {
    private func at(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }

    /// Rates cards Knew it until the session finishes or the cap is hit, advancing the clock after each rating.
    private func rateAll(_ harness: Harness, service: LearningService? = nil, step: TimeInterval = 5)
        async throws
    {
        let service = service ?? harness.service
        for _ in 0..<40 {
            guard case .card(let card) = try await service.currentStep() else { return }
            _ = try await service.reveal(presentationID: card.presentationID)
            _ = try await service.submitRating(presentationID: card.presentationID, rating: .knewIt)
            harness.clock.advance(step)
        }
    }

    // MARK: M2-T08 allowance and calendar

    func testThreeSessionsInOneDayIntroduceFiveNewItemsPerSession() async throws {
        let harness = try await makeHarness()
        for _ in 0..<3 {
            let started = try await harness.service.startPractice()
            XCTAssertEqual(started, .started)
            try await rateAll(harness)
            harness.clock.advance(3_600)
        }
        let snapshot = try await harness.snapshot()
        let introduced = snapshot.allowances["2027-01-04"]?.introducedEntryIDs ?? []
        XCTAssertEqual(introduced.count, 15, "three sessions in one day introduce five new items each")
        let newEvents = snapshot.events.filter { $0.context == .new }
        XCTAssertEqual(newEvents.count, 15)
        XCTAssertEqual(Set(newEvents.map(\.entryID)).count, 15, "no word is introduced twice")
        XCTAssertEqual(snapshot.states.count, 15)
    }

    func testSessionCrossingMidnightStopsAtFiveAndRecordsEachLocalDay() async throws {
        let clock = TestClock(at("2027-01-04T23:57:00Z"))
        let harness = try await makeHarness(clock: clock)
        try await harness.service.startPractice()
        for _ in 0..<6 {
            guard case .card(let card) = try await harness.service.currentStep() else { break }
            _ = try await harness.service.reveal(presentationID: card.presentationID)
            _ = try await harness.service.submitRating(presentationID: card.presentationID, rating: .knewIt)
            clock.advance(60)
        }
        let snapshot = try await harness.snapshot()
        let dayOne = Set(snapshot.allowances["2027-01-04"]?.introducedEntryIDs ?? [])
        let dayTwo = Set(snapshot.allowances["2027-01-05"]?.introducedEntryIDs ?? [])
        XCTAssertEqual(dayOne.count, 3, "23:57, 23:58 and 23:59 record on the first day")
        XCTAssertEqual(dayTwo.count, 2, "00:00 and 00:01 record on the new day, stopping at five per session")
        XCTAssertTrue(dayOne.isDisjoint(with: dayTwo))
        XCTAssertEqual(snapshot.events.filter { $0.localDayKey == "2027-01-05" }.count, 2)

        // Starting another session right after midnight introduces another five items.
        let started = try await harness.service.startPractice()
        XCTAssertEqual(started, .started)
        try await rateAll(harness)
        let afterSecond = try await harness.snapshot()
        XCTAssertEqual(afterSecond.states.count, 10)
    }

    func testChangingTheTimeZoneMovesNoDueDateAndKeepsStoredDayKeys() async throws {
        let clock = TestClock(at("2027-07-01T23:30:00Z"))
        let harness = try await makeHarness(clock: clock)
        try await harness.service.startPractice()
        try await harness.rateCurrent(.knewIt)
        let before = try await harness.snapshot()
        let first = try XCTUnwrap(before.events.first)
        XCTAssertEqual(first.localDayKey, "2027-07-01")

        // The same store, read from London: 23:30 UTC is already 00:30 on 2 July there.
        let london = LearningService(
            store: harness.store, catalog: harness.catalog, clock: clock,
            calendarProvider: .fixed("Europe/London")
        )
        guard case .card(let card) = try await london.currentStep() else { return XCTFail("expected a card") }
        _ = try await london.reveal(presentationID: card.presentationID)
        _ = try await london.submitRating(presentationID: card.presentationID, rating: .knewIt)

        let after = try await harness.snapshot()
        let stored = try XCTUnwrap(after.events.first { $0.eventID == first.eventID })
        XCTAssertEqual(stored, first, "the first event is append-only and unchanged")
        let londonEvent = try XCTUnwrap(after.events.first { $0.eventID != first.eventID })
        XCTAssertEqual(londonEvent.localDayKey, "2027-07-02")
        XCTAssertEqual(londonEvent.timezoneIdentifier, "Europe/London")
        XCTAssertEqual(after.states[first.entryID]?.dueAt, first.resultingDueAt)
    }

    /// Europe/London moves its clocks at 01:00 UTC on 28 March 2027. Intervals are elapsed 24-hour periods.
    func testDueDatesAreExactElapsedDaysAcrossLondonDaylightSaving() async throws {
        let clock = TestClock(at("2027-03-27T12:00:00Z"))
        let harness = try await makeHarness(clock: clock)
        try await harness.service.startPractice()
        try await rateAll(harness)
        let events = try await harness.snapshot().events
        let firstRating = try XCTUnwrap(events.min { $0.reviewedAt < $1.reviewedAt })
        XCTAssertEqual(firstRating.resultingDueAt.timeIntervalSince(firstRating.reviewedAt), 3 * 86_400)

        // Three days later, across the change. The first card is due and comes first in the session.
        let due = at("2027-03-30T12:00:00Z")
        clock.advance(due.timeIntervalSince(clock.now()))
        let london = LearningService(
            store: harness.store, catalog: harness.catalog, clock: clock,
            calendarProvider: .fixed("Europe/London")
        )
        let started = try await london.startPractice()
        XCTAssertEqual(started, .started)
        guard case .card(let card) = try await london.currentStep() else { return XCTFail("expected a card") }
        XCTAssertEqual(card.entry.id, firstRating.entryID)
        XCTAssertEqual(card.context, .scheduled)
        _ = try await london.reveal(presentationID: card.presentationID)
        _ = try await london.submitRating(presentationID: card.presentationID, rating: .knewIt)

        let snapshot = try await harness.snapshot()
        let review = try XCTUnwrap(snapshot.events.first { $0.context == .scheduled })
        XCTAssertEqual(review.resultingIntervalDays, 6)
        XCTAssertEqual(
            review.resultingDueAt.timeIntervalSince(review.reviewedAt), 6 * 86_400, "exactly six elapsed days"
        )
        XCTAssertEqual(review.reviewedAt, due)
    }

    // MARK: M3-T07 content merge and retirement

    func testACorrectionUnderTheSameIDKeepsEverySchedule() async throws {
        let harness = try await makeHarness()
        try await harness.service.startPractice()
        try await rateAll(harness)
        let before = try await harness.snapshot()

        let bundled = ContentService.bundled()
        var entries = try JSONDecoder().decode([VocabularyEntry].self, from: try bundled.entriesData())
        let index = try XCTUnwrap(entries.firstIndex { $0.id == "es-0001" })
        entries[index].englishPrimary = "to want (corrected wording)"
        let correctedData = try JSONEncoder().encode(entries)
        let fixture = ContentService(manifestData: bundled.manifestData, entriesData: { correctedData })
        let corrected = try fixture.load().catalog

        let after = try await harness.store.loadSnapshot(catalog: corrected)
        XCTAssertEqual(after.states, before.states)
        XCTAssertEqual(after.events, before.events)
        XCTAssertEqual(after.allowances, before.allowances)
        XCTAssertEqual(corrected.entry("es-0001")?.englishPrimary, "to want (corrected wording)")
        XCTAssertNotEqual(
            corrected.entry("es-0001")?.englishPrimary, before.catalog.entry("es-0001")?.englishPrimary)
    }

    func testARetiredEntryLeavesProgressButKeepsItsHistory() async throws {
        let harness = try await makeHarness()
        try await harness.service.startPractice()
        try await rateAll(harness)
        let before = try await harness.snapshot()
        let retiredID = try XCTUnwrap(before.events.first?.entryID)

        let bundled = ContentService.bundled()
        var entries = try JSONDecoder().decode([VocabularyEntry].self, from: try bundled.entriesData())
        let index = try XCTUnwrap(entries.firstIndex { $0.id == retiredID })
        entries[index].isRetired = true
        let retiredData = try JSONEncoder().encode(entries)
        let retired = try ContentService(manifestData: bundled.manifestData, entriesData: { retiredData })
            .load().catalog
        let service = LearningService(
            store: harness.store, catalog: retired, clock: harness.clock, calendarProvider: .fixed("UTC")
        )

        let home = try await service.home()
        XCTAssertEqual(home.introduced, 4, "a retired entry no longer counts as introduced")
        let after = try await harness.store.loadSnapshot(catalog: retired)
        XCTAssertEqual(after.events.count, 5, "history is retained")
        XCTAssertNotNil(after.states[retiredID], "the learning state is retained")
    }

    func testARetiredEntryMidSessionIsNotPresented() async throws {
        let clock = TestClock(at("2027-01-04T09:00:00Z"))
        let harness = try await makeHarness(clock: clock)
        try await harness.service.startPractice()
        try await rateAll(harness)
        let events = try await harness.snapshot().events
        let firstID = try XCTUnwrap(events.min { $0.reviewedAt < $1.reviewedAt }?.entryID)

        // Three days later the five are due. Start the session, then retire the first due item before it is shown.
        clock.advance(3 * 86_400 + 60)
        try await harness.service.startPractice()
        let bundled = ContentService.bundled()
        var entries = try JSONDecoder().decode([VocabularyEntry].self, from: try bundled.entriesData())
        let index = try XCTUnwrap(entries.firstIndex { $0.id == firstID })
        entries[index].isRetired = true
        let retiredData = try JSONEncoder().encode(entries)
        let retired = try ContentService(manifestData: bundled.manifestData, entriesData: { retiredData })
            .load().catalog
        let service = LearningService(
            store: harness.store, catalog: retired, clock: clock, calendarProvider: .fixed("UTC")
        )

        guard case .card(let card) = try await service.currentStep() else {
            return XCTFail("expected a card")
        }
        XCTAssertNotEqual(card.entry.id, firstID)
        XCTAssertEqual(card.context, .scheduled)
    }
}
