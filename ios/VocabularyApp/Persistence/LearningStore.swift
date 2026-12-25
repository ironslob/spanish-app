import Foundation
import LearningCore

/// Typed persistence failures. Messages never contain vocabulary or answers.
enum PersistenceError: Error, Equatable, CustomStringConvertible {
    case storeOpenFailed(String)
    case fetchFailed(String)
    case saveFailed(String)
    case corruptRecord(String)
    case activeSessionConflict
    case fixtureRefused

    var description: String {
        switch self {
        case .storeOpenFailed(let detail): return "The learning store could not be opened: \(detail)"
        case .fetchFailed(let detail): return "Reading the learning store failed: \(detail)"
        case .saveFailed(let detail): return "Saving failed: \(detail)"
        case .corruptRecord(let detail): return "A stored record is unreadable: \(detail)"
        case .activeSessionConflict: return "Another session is already active."
        case .fixtureRefused: return "Fixtures can only be seeded into a temporary store."
        }
    }
}

enum CommitResult: Sendable, Equatable {
    case committed
    /// A rating for this presentation already exists; nothing was written.
    case alreadyCommitted(ReviewEvent)
}

/// Everything the application services need from persistence. Business rules never live behind it.
protocol LearningStore: Sendable {
    func loadSnapshot(catalog: ContentCatalog) async throws -> LearningSnapshot
    func loadActiveSession() async throws -> SessionState?
    func loadSession(id: UUID) async throws -> SessionState?
    func event(forPresentationID id: UUID) async throws -> ReviewEvent?
    func events(forSessionID id: UUID) async throws -> [ReviewEvent]

    /// Writes the session and, in the same save, an optional allowance and settings change.
    func saveSession(_ session: SessionState, allowance: DailyAllowance?, settings: LearnerSettings?)
        async throws
    func saveSettings(_ settings: LearnerSettings) async throws

    /// Idempotent rating commit: event, state, allowance and session in one save; rollback on failure.
    func commit(_ transition: RatingTransition) async throws -> CommitResult

    /// Deletes every learning record. The store file stays in place, so the next read is a first start.
    func resetAll() async throws

    /// Test and fixture use only. Refused unless the store is temporary.
    func seed(states: [LearningState], allowances: [DailyAllowance], settings: LearnerSettings?) async throws
}
