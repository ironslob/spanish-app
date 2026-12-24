import Foundation
import LearningCore
import SwiftData

/// SwiftData `SchemaV1`. Every contract field exists from the start, including those first used in M3.
/// Frozen at the end of M1: any change needs a new `VersionedSchema`, a migration stage and a fixture test.
enum SchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] {
        [
            LearningStateRecord.self, ReviewEventRecord.self, SessionRecord.self,
            LearnerSettingsRecord.self, DailyAllowanceRecord.self,
        ]
    }

    @Model
    final class LearningStateRecord {
        @Attribute(.unique) var entryID: String
        var introducedAt: Date
        var lastReviewedAt: Date?
        var dueAt: Date
        var intervalDays: Int
        var lifetimeRatings: Int
        var lapseCount: Int
        var successfulScheduledStreak: Int
        var establishedAt: Date?
        var lastRatingRaw: String?
        var schedulerVersion: Int

        init(_ value: LearningState) {
            entryID = value.entryID
            introducedAt = value.introducedAt
            lastReviewedAt = value.lastReviewedAt
            dueAt = value.dueAt
            intervalDays = value.intervalDays
            lifetimeRatings = value.lifetimeRatings
            lapseCount = value.lapseCount
            successfulScheduledStreak = value.successfulScheduledStreak
            establishedAt = value.establishedAt
            lastRatingRaw = value.lastRating?.rawValue
            schedulerVersion = value.schedulerVersion
        }
    }

    /// Append-only during learning. Start over is the only path that deletes these records.
    @Model
    final class ReviewEventRecord {
        @Attribute(.unique) var eventID: UUID
        /// Idempotency key. Checked with an explicit fetch; the constraint is not relied on.
        var presentationID: UUID
        var sessionID: UUID
        var entryID: String
        var reviewedAt: Date
        var localDayKey: String
        var timezoneIdentifier: String
        var ratingRaw: String
        var contextRaw: String
        var priorIntervalDays: Int
        var resultingIntervalDays: Int
        var resultingDueAt: Date
        var schedulerVersion: Int

        init(_ value: ReviewEvent) {
            eventID = value.eventID
            presentationID = value.presentationID
            sessionID = value.sessionID
            entryID = value.entryID
            reviewedAt = value.reviewedAt
            localDayKey = value.localDayKey
            timezoneIdentifier = value.timezoneIdentifier
            ratingRaw = value.rating.rawValue
            contextRaw = value.context.rawValue
            priorIntervalDays = value.priorIntervalDays
            resultingIntervalDays = value.resultingIntervalDays
            resultingDueAt = value.resultingDueAt
            schedulerVersion = value.schedulerVersion
        }
    }

    /// At most one record has the `active` status. Arrays and maps are stored in `payload` as JSON.
    @Model
    final class SessionRecord {
        @Attribute(.unique) var id: UUID
        var statusRaw: String
        var kindRaw: String
        var startedAt: Date
        var completedAt: Date?
        var payload: Data

        init(id: UUID, statusRaw: String, kindRaw: String, startedAt: Date, completedAt: Date?, payload: Data)
        {
            self.id = id
            self.statusRaw = statusRaw
            self.kindRaw = kindRaw
            self.startedAt = startedAt
            self.completedAt = completedAt
            self.payload = payload
        }
    }

    @Model
    final class LearnerSettingsRecord {
        static let singletonKey = "learner-settings"

        @Attribute(.unique) var key: String
        var onboardingComplete: Bool
        var activeBand: Int
        var bandEntryBaselineEventID: UUID?
        var calibrationStatusRaw: String
        var calibrationSessionID: UUID?
        var schemaVersion: Int

        init(_ value: LearnerSettings) {
            key = Self.singletonKey
            onboardingComplete = value.onboardingComplete
            activeBand = value.activeBand
            bandEntryBaselineEventID = value.bandEntryBaselineEventID
            calibrationStatusRaw = value.calibration.status.rawValue
            calibrationSessionID = value.calibration.sessionID
            schemaVersion = value.schemaVersion
        }
    }

    @Model
    final class DailyAllowanceRecord {
        @Attribute(.unique) var localDayKey: String
        var timezoneIdentifier: String
        var allowanceCeiling: Int
        var introducedEntryIDs: [String]

        init(_ value: DailyAllowance) {
            localDayKey = value.localDayKey
            timezoneIdentifier = value.timezoneIdentifier
            allowanceCeiling = value.allowanceCeiling
            introducedEntryIDs = value.introducedEntryIDs
        }
    }
}

typealias LearningStateRecord = SchemaV1.LearningStateRecord
typealias ReviewEventRecord = SchemaV1.ReviewEventRecord
typealias SessionRecord = SchemaV1.SessionRecord
typealias LearnerSettingsRecord = SchemaV1.LearnerSettingsRecord
typealias DailyAllowanceRecord = SchemaV1.DailyAllowanceRecord

enum LearningMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}

// MARK: - Mappers (no business rules)

extension LearningStateRecord {
    func update(from value: LearningState) {
        introducedAt = value.introducedAt
        lastReviewedAt = value.lastReviewedAt
        dueAt = value.dueAt
        intervalDays = value.intervalDays
        lifetimeRatings = value.lifetimeRatings
        lapseCount = value.lapseCount
        successfulScheduledStreak = value.successfulScheduledStreak
        establishedAt = value.establishedAt
        lastRatingRaw = value.lastRating?.rawValue
        schedulerVersion = value.schedulerVersion
    }

    func toValue() -> LearningState {
        LearningState(
            entryID: entryID, introducedAt: introducedAt, lastReviewedAt: lastReviewedAt, dueAt: dueAt,
            intervalDays: intervalDays, lifetimeRatings: lifetimeRatings, lapseCount: lapseCount,
            successfulScheduledStreak: successfulScheduledStreak, establishedAt: establishedAt,
            lastRating: lastRatingRaw.flatMap(Rating.init(rawValue:)), schedulerVersion: schedulerVersion
        )
    }
}

extension ReviewEventRecord {
    func toValue() throws -> ReviewEvent {
        guard let rating = Rating(rawValue: ratingRaw), let context = ReviewContext(rawValue: contextRaw)
        else {
            throw PersistenceError.corruptRecord("ReviewEvent \(eventID) has an unknown rating or context.")
        }
        return ReviewEvent(
            eventID: eventID, presentationID: presentationID, sessionID: sessionID, entryID: entryID,
            reviewedAt: reviewedAt, localDayKey: localDayKey, timezoneIdentifier: timezoneIdentifier,
            rating: rating, context: context, priorIntervalDays: priorIntervalDays,
            resultingIntervalDays: resultingIntervalDays, resultingDueAt: resultingDueAt,
            schedulerVersion: schedulerVersion
        )
    }
}

extension SessionRecord {
    func update(from value: SessionState) throws {
        statusRaw = value.status.rawValue
        kindRaw = value.kind.rawValue
        startedAt = value.startedAt
        completedAt = value.completedAt
        payload = try Self.encoder.encode(value)
    }

    func toValue() throws -> SessionState {
        do {
            return try Self.decoder.decode(SessionState.self, from: payload)
        } catch {
            throw PersistenceError.corruptRecord("Session \(id) could not be decoded.")
        }
    }

    static func make(_ value: SessionState) throws -> SessionRecord {
        SessionRecord(
            id: value.id, statusRaw: value.status.rawValue, kindRaw: value.kind.rawValue,
            startedAt: value.startedAt, completedAt: value.completedAt,
            payload: try encoder.encode(value)
        )
    }

    private static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return decoder
    }
}

extension LearnerSettingsRecord {
    func update(from value: LearnerSettings) {
        onboardingComplete = value.onboardingComplete
        activeBand = value.activeBand
        bandEntryBaselineEventID = value.bandEntryBaselineEventID
        calibrationStatusRaw = value.calibration.status.rawValue
        calibrationSessionID = value.calibration.sessionID
        schemaVersion = value.schemaVersion
    }

    func toValue() -> LearnerSettings {
        LearnerSettings(
            onboardingComplete: onboardingComplete, activeBand: activeBand,
            bandEntryBaselineEventID: bandEntryBaselineEventID,
            calibration: CalibrationProgress(
                status: CalibrationStatus(rawValue: calibrationStatusRaw) ?? .notStarted,
                sessionID: calibrationSessionID
            ),
            schemaVersion: schemaVersion
        )
    }
}

extension DailyAllowanceRecord {
    func update(from value: DailyAllowance) {
        timezoneIdentifier = value.timezoneIdentifier
        allowanceCeiling = value.allowanceCeiling
        introducedEntryIDs = value.introducedEntryIDs
    }

    func toValue() -> DailyAllowance {
        DailyAllowance(
            localDayKey: localDayKey, timezoneIdentifier: timezoneIdentifier,
            allowanceCeiling: allowanceCeiling, introducedEntryIDs: introducedEntryIDs
        )
    }
}
