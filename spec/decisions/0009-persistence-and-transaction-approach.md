# ADR 0009: SwiftData persistence and the rating transaction
Status: Accepted · 26 November 2026 · Milestone 1 (M1-T08, M1-T10)

## Decision
- SwiftData `SchemaV1` (a `VersionedSchema`) with a `SchemaMigrationPlan` that currently has one schema and no stages. All contract fields exist from V1, including those first used by calibration and progression. SchemaV1 is frozen from this point; any change needs `SchemaV2`, a migration stage, a fixture store and a migration test.
- One `@ModelActor` (`SwiftDataLearningStore`) owns the only writing `ModelContext`. Autosave is off. Each transaction ends in a single `save()`; any error calls `rollback()` and throws a typed `PersistenceError`. Error messages contain no vocabulary or answers.
- Idempotency is an explicit fetch by `presentationID` inside the same serialised context as the insert. `@Attribute(.unique)` is declared as a constraint, but nothing relies on it because SwiftData treats unique conflicts as upserts.
- `ReviewEvent` records are append-only. The session is stored as a JSON payload plus `status` and `kind` columns, so "at most one active session" can be queried and enforced.
- `LearningService` is also an actor. Rating, session and settings operations are serialised twice over (service and store), so concurrent duplicate submissions produce exactly one event.
- The store lives in `Application Support/<bundle identifier>/learning.store`, so Debug (`.dev`) and Release never share data.
- A store that fails to open is never deleted, moved or recreated; the app shows an error screen. Content failures never touch the store.
- `loadSnapshot` reads every event. That is fine for personal use (thousands of rows); revisit if events pass roughly 100,000.

## Consequences
- Progress evaluation is simple and pure, at the cost of an O(events) read per operation.
- The injected-save-failure hook (ADR 0010) lives inside the store so the rollback path itself is tested.
