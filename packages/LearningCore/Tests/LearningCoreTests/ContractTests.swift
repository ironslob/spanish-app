import Foundation
import Testing

@testable import LearningCore

@Suite("Contract types")
struct ContractTests {
    private func roundTrip<T: Codable & Equatable>(_ value: T) throws -> T {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return try decoder.decode(T.self, from: try encoder.encode(value))
    }

    @Test("Every Codable contract type round-trips unchanged")
    func codableRoundTrips() throws {
        let entry = makeEntry("e1-01", band: 1, rank: 1, pos: "noun")
        #expect(try roundTrip(entry) == entry)
        #expect(try roundTrip(makeCatalog().manifest) == makeCatalog().manifest)
        let state = makeState("e1-01", interval: 24, streak: 4, due: t0, lapses: 2, establishedAt: t0)
        #expect(try roundTrip(state) == state)
        let event = makeEvent(id: 7, at: t0, rating: .alreadyKnow, context: .calibration)
        #expect(try roundTrip(event) == event)
        let allowance = DailyAllowance(
            localDayKey: "2027-01-04", timezoneIdentifier: "Europe/London",
            allowanceCeiling: 2, introducedEntryIDs: ["a", "b"]
        )
        #expect(try roundTrip(allowance) == allowance)
        let settings = LearnerSettings(
            onboardingComplete: true, activeBand: 2, bandEntryBaselineEventID: UUID(),
            calibration: CalibrationProgress(status: .completed, sessionID: UUID())
        )
        #expect(try roundTrip(settings) == settings)
        #expect(try roundTrip(utc) == utc)
        let record = ReviewRecord(entryID: "a", contentVersion: 1, status: .approved, reviewer: "R")
        #expect(try roundTrip(record) == record)
    }

    @Test("A session with every field populated round-trips, including retry bookkeeping")
    func sessionRoundTrip() throws {
        var session = SessionState(
            id: UUID(), kind: .practice, startedAt: t0, presentationLimit: 20,
            pendingEntryIDs: ["a", "b", "c"]
        )
        session.ratedCount = 4
        session.retryEligibilityByEntry = ["a": RetryRequest(requestOrder: 1, eligibleAfterRatedCount: 4)]
        session.retriesUsedByEntry = ["a": 1]
        session.currentPresentationID = UUID()
        session.currentEntryID = "b"
        session.currentContext = .scheduled
        session.revealState = .revealed
        session.entryIDsAlreadyPresented = ["a", "b"]
        session.latestNonRetryRatingByEntry = ["a": .forgot]
        session.lastRatedEntryID = "a"
        session.retryRequestCounter = 1
        #expect(try roundTrip(session) == session)
    }

    @Test("Rating and context raw values are stable because they are persisted")
    func rawValuesAreStable() {
        #expect(Rating.allCases.map(\.rawValue) == ["forgot", "struggled", "knewIt", "alreadyKnow"])
        #expect(ReviewContext.allCases.map(\.rawValue) == ["calibration", "new", "scheduled", "retry"])
        #expect(SessionStatus.active.rawValue == "active")
        #expect(SessionStatus.completed.rawValue == "completed")
        #expect(SessionStatus.ended.rawValue == "ended")
    }

    @Test("Typed errors have readable descriptions")
    func errorDescriptions() {
        #expect(ContentError.noUsableEntries.description.contains("No valid vocabulary"))
        #expect(SessionTransitionError.answerNotRevealed.description.contains("revealed"))
        #expect(ContentIssue(severity: .error, entryID: "x", message: "m").description == "error: [x] m")
    }
}
