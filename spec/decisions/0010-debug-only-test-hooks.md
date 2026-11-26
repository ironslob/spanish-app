# ADR 0010: DEBUG-only launch-argument test hooks
Status: Accepted · 26 November 2026 · Milestone 1 (M1-T13)

## Decision
- Hooks are read in `App/TestHooks.swift` inside `#if DEBUG`, so they are compiled out of Release. Verified by searching the Release binary for `uiTest` strings (none) against the Debug binary (present).
- Arguments: `-uiTestStore temporary`, `-uiTestStorePath <dir>` (relaunch tests), `-uiTestNow <ISO-8601>` (the clock starts there and advances with process uptime), `-uiTestTimeZone <id>`, `-uiTestFixture <name>`, `-uiTestFailNextSave`.
- Fixtures (`onboarded`, `dueItems`, `allowanceUsed`) are seeded through `LearningStore.seed`, which throws `fixtureRefused` unless the store was opened as temporary. A real store can never be reset by a hook.
- `-uiTestFailNextSave` fails only the next rating commit (not session or settings writes), inside the store's transaction so rollback is exercised.
- Hosted unit tests start the app process too; when `XCTestConfigurationFilePath` is set (DEBUG only) the app stays inert and opens no store.

## Consequences
- UI tests are deterministic without sleeping to simulate time.
