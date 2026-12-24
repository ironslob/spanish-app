import Foundation
import LearningCore
import SwiftData

#if DEBUG
    /// Makes the next N commits fail once, to exercise rollback and Retry save. Debug builds only.
    final class SaveFaultInjector: @unchecked Sendable {
        private let lock = NSLock()
        private var remaining = 0

        func failNext(_ count: Int = 1) {
            lock.lock()
            remaining = count
            lock.unlock()
        }

        func consume() -> Bool {
            lock.lock()
            defer { lock.unlock() }
            guard remaining > 0 else { return false }
            remaining -= 1
            return true
        }
    }
#endif

/// The one persistence actor. Every write is serialised here, with autosave off and exactly one `save()`
/// per transaction. On any error the context is rolled back and a typed `PersistenceError` is thrown.
@ModelActor
actor SwiftDataLearningStore: LearningStore {
    private var isTemporary = false
    #if DEBUG
        nonisolated let faults = SaveFaultInjector()
    #endif

    func configure(isTemporary: Bool) {
        modelContext.autosaveEnabled = false
        self.isTemporary = isTemporary
    }

    // MARK: Reads

    func loadSnapshot(catalog: ContentCatalog) async throws -> LearningSnapshot {
        do {
            let states = try modelContext.fetch(FetchDescriptor<LearningStateRecord>()).map { $0.toValue() }
            let events = try modelContext.fetch(FetchDescriptor<ReviewEventRecord>()).map { try $0.toValue() }
            let allowances = try modelContext.fetch(FetchDescriptor<DailyAllowanceRecord>()).map {
                $0.toValue()
            }
            let settings = try fetchSettings()?.toValue() ?? LearnerSettings()
            return LearningSnapshot(
                catalog: catalog,
                states: Dictionary(uniqueKeysWithValues: states.map { ($0.entryID, $0) }),
                settings: settings,
                allowances: Dictionary(uniqueKeysWithValues: allowances.map { ($0.localDayKey, $0) }),
                events: events
            )
        } catch let error as PersistenceError {
            throw error
        } catch {
            throw PersistenceError.fetchFailed(String(describing: type(of: error)))
        }
    }

    func loadActiveSession() async throws -> SessionState? {
        let active = SessionStatus.active.rawValue
        var descriptor = FetchDescriptor<SessionRecord>(predicate: #Predicate { $0.statusRaw == active })
        descriptor.fetchLimit = 2
        let records = try fetch(descriptor)
        guard let first = records.first else { return nil }
        if records.count > 1 { throw PersistenceError.activeSessionConflict }
        return try first.toValue()
    }

    func loadSession(id: UUID) async throws -> SessionState? {
        try fetchSession(id: id)?.toValue()
    }

    func event(forPresentationID id: UUID) async throws -> ReviewEvent? {
        try fetchEvent(presentationID: id)?.toValue()
    }

    func events(forSessionID id: UUID) async throws -> [ReviewEvent] {
        let records = try fetch(
            FetchDescriptor<ReviewEventRecord>(predicate: #Predicate { $0.sessionID == id }))
        return try records.map { try $0.toValue() }.sorted(by: ReviewEvent.isOrderedBefore)
    }

    // MARK: Writes

    func saveSession(_ session: SessionState, allowance: DailyAllowance?, settings: LearnerSettings?)
        async throws
    {
        try transaction {
            if session.status == .active, let other = try activeSessionID(), other != session.id {
                throw PersistenceError.activeSessionConflict
            }
            try upsert(session)
            if let allowance { try upsert(allowance) }
            if let settings { try upsert(settings) }
        }
    }

    func saveSettings(_ settings: LearnerSettings) async throws {
        try transaction { try upsert(settings) }
    }

    func commit(_ transition: RatingTransition) async throws -> CommitResult {
        // Explicit idempotency check inside the same serialised context as the insert.
        if let existing = try fetchEvent(presentationID: transition.event.presentationID) {
            return .alreadyCommitted(try existing.toValue())
        }
        try transaction(injectFault: true) {
            modelContext.insert(ReviewEventRecord(transition.event))
            try upsert(transition.state)
            if let allowance = transition.allowance { try upsert(allowance) }
            try upsert(transition.session)
        }
        return .committed
    }

    func resetAll() async throws {
        try transaction {
            try deleteAll(LearningStateRecord.self)
            try deleteAll(ReviewEventRecord.self)
            try deleteAll(SessionRecord.self)
            try deleteAll(DailyAllowanceRecord.self)
            try deleteAll(LearnerSettingsRecord.self)
        }
    }

    func seed(states: [LearningState], allowances: [DailyAllowance], settings: LearnerSettings?) async throws
    {
        guard isTemporary else { throw PersistenceError.fixtureRefused }
        try transaction {
            for state in states { try upsert(state) }
            for allowance in allowances { try upsert(allowance) }
            if let settings { try upsert(settings) }
        }
    }

    // MARK: Internals

    /// Runs `body`, then saves once. Any failure rolls the whole transaction back.
    private func transaction(injectFault: Bool = false, _ body: () throws -> Void) throws {
        do {
            try body()
            #if DEBUG
                // Only rating commits are fault-injectable (-uiTestFailNextSave), never session or settings writes.
                if injectFault, faults.consume() { throw PersistenceError.saveFailed("Injected failure") }
            #endif
            try modelContext.save()
        } catch {
            modelContext.rollback()
            if let error = error as? PersistenceError { throw error }
            throw PersistenceError.saveFailed(String(describing: type(of: error)))
        }
    }

    private func fetch<T: PersistentModel>(_ descriptor: FetchDescriptor<T>) throws -> [T] {
        do {
            return try modelContext.fetch(descriptor)
        } catch {
            throw PersistenceError.fetchFailed(String(describing: type(of: error)))
        }
    }

    private func deleteAll<T: PersistentModel>(_ type: T.Type) throws {
        for record in try fetch(FetchDescriptor<T>()) {
            modelContext.delete(record)
        }
    }

    private func fetchSettings() throws -> LearnerSettingsRecord? {
        let key = LearnerSettingsRecord.singletonKey
        var descriptor = FetchDescriptor<LearnerSettingsRecord>(predicate: #Predicate { $0.key == key })
        descriptor.fetchLimit = 1
        return try fetch(descriptor).first
    }

    private func fetchSession(id: UUID) throws -> SessionRecord? {
        var descriptor = FetchDescriptor<SessionRecord>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try fetch(descriptor).first
    }

    private func fetchEvent(presentationID: UUID) throws -> ReviewEventRecord? {
        var descriptor = FetchDescriptor<ReviewEventRecord>(
            predicate: #Predicate { $0.presentationID == presentationID })
        descriptor.fetchLimit = 1
        return try fetch(descriptor).first
    }

    private func activeSessionID() throws -> UUID? {
        let active = SessionStatus.active.rawValue
        var descriptor = FetchDescriptor<SessionRecord>(predicate: #Predicate { $0.statusRaw == active })
        descriptor.fetchLimit = 1
        return try fetch(descriptor).first?.id
    }

    private func upsert(_ state: LearningState) throws {
        let id = state.entryID
        var descriptor = FetchDescriptor<LearningStateRecord>(predicate: #Predicate { $0.entryID == id })
        descriptor.fetchLimit = 1
        if let record = try fetch(descriptor).first {
            record.update(from: state)
        } else {
            modelContext.insert(LearningStateRecord(state))
        }
    }

    private func upsert(_ allowance: DailyAllowance) throws {
        let key = allowance.localDayKey
        var descriptor = FetchDescriptor<DailyAllowanceRecord>(
            predicate: #Predicate { $0.localDayKey == key })
        descriptor.fetchLimit = 1
        if let record = try fetch(descriptor).first {
            record.update(from: allowance)
        } else {
            modelContext.insert(DailyAllowanceRecord(allowance))
        }
    }

    private func upsert(_ session: SessionState) throws {
        if let record = try fetchSession(id: session.id) {
            try record.update(from: session)
        } else {
            modelContext.insert(try SessionRecord.make(session))
        }
    }

    private func upsert(_ settings: LearnerSettings) throws {
        if let record = try fetchSettings() {
            record.update(from: settings)
        } else {
            modelContext.insert(LearnerSettingsRecord(settings))
        }
    }
}

// MARK: - Store factory

enum StoreFactory {
    static let schema = Schema(versionedSchema: SchemaV1.self)

    /// `Application Support/<bundle id>/learning.store`. Debug and Release use different bundle identifiers,
    /// so their stores never share a location.
    static func defaultStoreURL(bundleIdentifier: String) throws -> URL {
        let base = try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        )
        let directory = base.appendingPathComponent(bundleIdentifier, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent("learning.store")
    }

    /// Opens (or creates) the store at `url`. A store that fails to open is never deleted, moved or recreated.
    static func openContainer(at url: URL) throws -> ModelContainer {
        do {
            let configuration = ModelConfiguration(schema: schema, url: url)
            return try ModelContainer(
                for: schema, migrationPlan: LearningMigrationPlan.self, configurations: [configuration])
        } catch {
            throw PersistenceError.storeOpenFailed(String(describing: type(of: error)))
        }
    }

    static func openStore(at url: URL, isTemporary: Bool = false) async throws -> SwiftDataLearningStore {
        let container = try openContainer(at: url)
        let store = SwiftDataLearningStore(modelContainer: container)
        await store.configure(isTemporary: isTemporary)
        return store
    }
}
