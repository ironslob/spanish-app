# Build plan
Version 1.0 · 26 November 2026 · Generated from specification pack v1.0 before implementation

This plan turns the four specifications into ordered, verifiable work. It does not change scope. If this plan and a specification disagree, the specification wins: fix this plan and record the reason.

Read first: [product.md](product.md), [architecture.md](architecture.md), [implementation.md](implementation.md), [infrastructure.md](infrastructure.md), then [/AGENT-RULES.md](../AGENT-RULES.md).

## 0. How to use this plan
- Work on the first milestone in the status table that is not Complete. Do its tasks in ID order unless the dependency column allows otherwise.
- A task is done when its "Done when" condition is demonstrated, not when the code is written.
- A milestone is Complete only when every acceptance criterion has passing evidence, the specs and the code agree, and the module notes are updated ([implementation.md §8](implementation.md)).
- Record evidence (command, date, result, environment) in the status table and in the relevant module notes file. Anything that could not run is recorded as Not run, with the reason; it never counts as a pass.
- Make material decisions as short ADRs in [/spec/decisions/](decisions/). Section 7 lists the ADRs this plan expects.

## 1. Status
| Milestone | State | Evidence | Outstanding |
|---|---|---|---|
| M1 Complete offline flashcard loop | **Blocked** on content review; all tasks M1-T01 to T14 built | Previous Mac evidence (26–27 Nov 2026) is in `ios/NOTES.md`. Linux re-check on 24 Dec 2026: core purity PASS; LearningCore 106 tests PASS; prototype validation PASS on 720 entries (200 verbs and nouns plus 40 phrases per band). Format PASS with the Linux `swift-format` from Swift 6.2. iOS build and tests NOT RUN on this Linux host. | Reviewed-entry criteria stay Blocked: all 720 entries are `pending` (no `<CONTENT_REVIEWER>`). Not run: iOS 17 and iOS 27.0 simulator runtimes, manual VoiceOver, aeroplane-mode, and this alignment change on a simulator. |
| M2 Adaptive review and controlled new words | **In progress** (logic complete; Linux scenario re-check recorded; iOS re-run outstanding) | Required cases 1 to 9 and the retired-entry half of case 11 in LearningCore tests; case 10 and M2-T08 calendar cases in `AllowanceAndContentTests`. On 24 Dec 2026 the M2-T09 scenarios were checked against the task wording: 14-day history, missed month (sessions of 20, carry-forward), repeated forgetting, and no due items. LearningCore scenarios passed three times on Linux. | M2 stays open until the iOS integration and UI suites are re-run on the pinned simulator, and until the owner accepts the scenario check. |
| M3 Starting level and vocabulary progression | **In progress** (logic and UI built; content drafted, unreviewed) | Calibration and promotion table tests; onboarding UI tests from the previous Mac run. On 24 Dec 2026: known-ID deletion test already present; exhausted-band scenario added (active band exhausted, lower band still used, higher band stays locked); content-merge integration tests now reload a second JSON fixture; calibration skip now rates five cards; integration tests added for starting bands 1 and 2. Later on 24 Dec 2026, ADR 0017: LearningCore 108 tests PASS on Linux, including an all-unknown check that ends after 12 cards. Those iOS tests are NOT RUN on this Linux host. | M3-T08 content is drafted (720 entries) and unreviewed. Release profile fails on 720 unapproved entries; mix cap holds (40 of 240). Selection log still records chosen entries only, not every scanned pool candidate (SOURCES section 7). Calibration Don't know and the 12-card end need an iOS re-run. |
| M4 Reliable personal TestFlight release | **Not started** (privacy manifest and accessibility audit done early) | | M3; Apple developer access; release inputs (section 2.3); CI; physical device |

States: Not started, In progress, Blocked (give the reason), Complete.

## 2. Toolchain and environment

### 2.1 Observed on the build Mac (26 November 2026; Xcode updated from 27.0 to 27.2 after planning)
| Item | Value |
|---|---|
| macOS | 27.2.1 (26B131) |
| Xcode | 27.2 (27B52); the plan was written against 27.0 (27A266a) |
| Swift | 6.4.2 (swiftlang-6.4.2.1.9) |
| iOS SDK | iOS 27.2; deployment target iOS 17.0 compiles |
| Installed iOS simulator runtimes | 18.1, 26.5 usable; 27.0 is registered but not mounted (ADR 0012); no iOS 17 runtime |
| Formatter | `swift-format`, bundled with the Xcode toolchain (`xcrun swift-format`) |
| Project generator | XcodeGen 2.46.0 (Homebrew) |
| GitHub CLI | installed |
| Git repository | initialised, no commits and no remote at the time of the first full build |

### 2.2 Pinning rules
- M1-T01 records the exact versions in `scripts/toolchain.env`: Xcode version and build, Swift version, XcodeGen version plus release-archive checksum, simulator device name and OS version. Scripts and CI read this file, and README repeats it.
- The default simulator destination is `iPhone 17` on `iOS 26.5` (ADR 0012; it was `iOS 27.0` at planning, and the runtime is not usable on the build Mac). Scripts resolve the device identifier at run time with `xcrun simctl list devices available --json`. Device identifiers are never hard-coded or invented.
- Minimum deployment target: iOS 17.0. Install an iOS 17.x simulator runtime (Xcode > Settings > Components, or `xcodebuild -downloadPlatform iOS -buildVersion <17.x>`) and run the integration tests on it at least once per milestone. If the runtime can't be installed, record that as Not run.
- No floating "latest" tools or runner images after M1-T01. Changing a pinned version is an ADR-worthy change and must update `toolchain.env`, README and CI together.
- Linux can run content validation and LearningCore tests (Foundation only), but that is never evidence that the iOS app builds.

### 2.3 Release inputs (placeholders; never fabricate values)
| Placeholder | Needed by | Blocks |
|---|---|---|
| `<REPO_OWNER>` and git remote | M4-T05 CI and branch protection | CI checks running; not local work |
| `<APP_NAME>` (display name) | M1-T07 uses the placeholder; final value by M4 | Distribution only |
| `<BUNDLE_ID>` | Temporary id `com.codebrewery.vocabulary` is in `ios/Config/Signing.xcconfig.example`; a final App Store id can replace it later | Distribution only |
| `<APPLE_TEAM_ID>` | Team `547PA5L58A` (same Individual team as Courtlet) is in the signing example; local builds read gitignored `ios/Config/Signing.xcconfig` | Signing and distribution |
| Signing certificate, provisioning, App Store Connect API key | M4-T06, M4-T11 | Signed archive and TestFlight |
| `<CONTENT_REVIEWER>` (Spanish-competent) | M1 content sign-off, M3, M4-T09 | "Reviewed" acceptance and release |

Internal target and module names (`VocabularyApp`, `LearningCore`) are engineering names, not the product name.

## 3. Spec gaps, contradictions and blockers
Settled decisions are not reopened. Each item below is either a sequencing conflict between spec sections or a detail the specs leave open; each has a resolution that stays within scope.

### 3.1 Contradictions and sequencing conflicts (resolved here)
1. **Scheduler sequencing.** Milestone 1 must save a rating with a resulting interval and due date (the ReviewEvent contract requires `resultingIntervalDays` and `resultingDueAt`), but "Implement scheduler v1" is a Milestone 2 task. Resolution: M1 implements the pure `schedule()` function for the first-rated and scheduled-review contexts, as `schedulerVersion = 1` with no throwaway placeholder. It also enforces the base cap of 5 new words per local day, so that development data never violates a product rule. M2 completes scheduler v1: same-session retry handling, the 180-day interval cap, adaptive ceilings, the backlog rule, accurate counters and the full required-case table. A Forgot rating in M1 records the retry request in the session, but M1 doesn't present retries yet (noted in `packages/LearningCore/NOTES.md`). ADR planned (section 7).
2. **Home empty state versus "today's practice is complete".** Product §5 gives the copy "Nothing due. Come back later or learn a few new words." Originally an intermediate state disabled Practise when a daily allowance hit zero; [ADR 0021](decisions/0021-unlimited-daily-practice.md) removed the daily cap and retired that state. Home now has two ready empty-queue states:
   - Nothing due, unseen entries remain in unlocked bands: the specified copy verbatim, with Practise enabled.
   - Nothing due and no unseen, non-retired entries in any unlocked band: an accurate message that all available items have been met and due reviews will continue to appear, with Practise disabled until something is due.

   No streak, guilt or overdue wording. ADR 0011, amended by ADR 0021.
3. **Retries during calibration.** Product §4 describes 12 calibration cards. An earlier resolution followed architecture §4 and allowed same-session retries after a calibration Forgot. After device use, the owner replaced that rule ([ADR 0017](decisions/0017-calibration-dont-know-no-retries.md)): a calibration miss is Don't know, stored as Forgot, schedules one day, and does not retry. The session ends when all 12 sample cards have a first rating. The counter shows "n of 12".
4. **"Already know" and reveal gating** (decided; [ADR 0001](decisions/0001-calibration-already-know.md)). "Already know" appears only on calibration cards, before reveal, as an alternative to Show answer. It is stored as its own rating value (`alreadyKnow`), schedules exactly like Knew it, and counts as Knew it for the starting-band thresholds. The rule "rating only after reveal" (M1 acceptance) applies to the three ratings shown after reveal, and is unaffected. On a calibration card those ratings are Don't know, Struggled and Knew it (ADR 0017). Selecting Already know never exposes the answer.

### 3.2 Under-specified details (engineering judgement; ADR at the named task)
| Detail | Resolution | Task |
|---|---|---|
| Manifest `entryCount` with retired entries | Counts every entry in the bundled file, including retired ones. The validator also reports active counts per band, and the prototype and release thresholds count active entries. | M1-T05 |
| Entry `contentVersion` | Integer: the manifest content version in which the entry was added or last edited. Must be ≤ the manifest `contentVersion`. | M1-T05 |
| Entry IDs | Opaque, never reused (for example `es-0001`), never derived from the displayed Spanish term. Separate senses get separate IDs. An append-only `content/history/known-ids.json` stops IDs being deleted or reused; removal is done by retirement. | M1-T05 |
| `lifetimeRatings`, `lastReviewedAt` | `lifetimeRatings` is an integer count of every committed rating, including calibration and retries. `lastReviewedAt` and `lastRating` update on every committed rating, including retries; interval, due date, streak and lapses follow architecture §4. | M1-T04 |
| `establishedAt` | Set the first time the Established condition becomes true; never cleared. "Established" itself is always derived. | M1-T04 |
| Progress counts and retired entries | Introduced, Established and due counts exclude retired entries and orphaned states (an ID absent from the catalogue). History is retained. | M2-T07 |
| Backlog detection | Derived from the size of the session's immutable due snapshot (`ordered pending entryIDs`), so no extra field is needed. | M2-T05 |
| Allowance across midnight or a timezone change | Each new-item selection uses the DailyAllowance for the local day at that moment. If none exists yet, it is created with the ceiling calculated then; within a day the stored ceiling only falls. A timezone change that maps back to an existing day key reuses that record. | M2-T08 |
| When band progress is evaluated | At session start, before new-item selection, inside the session-start transaction. | M3-T05 |
| Promotion baseline ordering | Events "since entry into this band" are those ordered after the baseline event by (`reviewedAt`, `eventID`). The baseline is set to the last committed event at promotion, or to the last calibration event (nil for Beginner) at onboarding. | M3-T05 |
| Every-fifth ordinal | Ordinal = 1 + the number of committed `new`-context events. Calibration events don't count. Applies only when `activeBand > 1`. | M3-T06 |
| Content composition (owner direction, [ADR 0003](decisions/0003-content-composition-verbs-nouns.md), amended by [ADR 0013](decisions/0013-phrases-class.md) and [ADR 0014](decisions/0014-conjugated-chunks.md)) | Verbs and nouns from a conversational frequency list form the core (200 per band). Fixed travel phrases are a third class (`phrase`), capped at one third of each band's active entries; conjugated verb forms are taught only as chunks inside phrases. Product spec v1.2 §3, §7 and §9 were amended to match. | M1-T05, M3-T08 |
| Product focus (owner direction, [ADR 0004](decisions/0004-product-focus-travel-conversation.md)) | The goal is conversational Spanish for travel. Ranking is travel-weighted, and core verbs (for example `ser`, `estar`, `tener`) still rank highly. Product spec v1.1 §1, §2, §7, §8 and §9 were amended to match. | M1-T05, M3-T08 |
| Frequency source and selection ([ADR 0005](decisions/0005-frequency-source-and-selection-method.md)) | FrequencyWords Spanish 2018 (CC BY-SA 4.0) plus the ODbL lemma table, both pinned by commit and checksum in `content/sources/SOURCES.md`. Pool of the 10,000 most frequent lemmas; verbs and nouns labelled `core`, `travel` or `other`; `core` and `travel` first. Bands are tiers of that order. | M1-T05 |
| Comparison of ratios | Use integer arithmetic (`knew * 100 >= 60 * total`) to avoid floating-point boundary errors at 0.60 and 0.80. | M2-T04 |

### 3.3 Blockers and external dependencies
- **Content reviewer not named.** Development proceeds with entries drafted with AI assistance and marked `pending` ([ADR 0002](decisions/0002-content-drafting-and-review.md)). M1's "60 reviewed entries" criterion, M3's content dependency and M4's release sign-off stay Blocked until `<CONTENT_REVIEWER>` approves. Report this explicitly; don't mark it complete.
- **Release inputs missing** (section 2.3). These block signing and distribution only; local builds, simulator runs and tests proceed without them.
- **Git remote exists; CI has not been set up.** The repository is on GitHub. CI and branch protection are Milestone 4 (M4-T05) and stay Not run until that work is done.
- **Content licence.** Entries carry `licence = CC BY-SA 4.0` and attribution is kept in `content/sources/SOURCES.md`. ADR 0020 allows the web companion and its vocabulary JSON to be published on GitHub Pages, with attribution on Home. The owner made the repository public on 25 December 2026 so Pages could be enabled. Publishing the iPhone app still needs a further owner decision.
- **Hosted CI toolchain availability.** GitHub-hosted macOS runners may not offer Xcode 27.0. At M4-T05, pick a runner image whose software list includes the pinned Xcode. If none exists, record CI check 4 as Blocked in an ADR (options: wait, or a self-hosted runner if the owner approves). Never substitute a different Xcode silently.
- **iOS 17 simulator runtime** is not installed (section 2.2). This is a risk to minimum-version verification, not a blocker for development.

## 4. Cross-cutting design

### 4.1 Target repository layout
```
/AGENTS.md                      pointer to /AGENT-RULES.md
/AGENT-RULES.md                 root agent rules
/README.md                      engineer onboarding (rewritten in M1, completed in M4)
/.swift-format                  formatter configuration
/.gitignore
/spec/                          four specs, build-plan.md, decisions/
/ios/
  AGENT-RULES.md, NOTES.md
  project.yml                   XcodeGen source of truth; .xcodeproj is generated and gitignored
  VocabularyApp/
    App/                        entry point, dependency wiring, launch-argument test hooks (DEBUG only)
    UI/Home, UI/Card, UI/Summary, UI/Onboarding, UI/Common
    Services/                   SessionService, RatingService, ContentService, OnboardingService, Diagnostics
    Persistence/                SwiftData schema versions, migration plan, record mappers, store factory
    Resources/                  asset catalogue, PrivacyInfo.xcprivacy
  VocabularyAppTests/           integration tests with real temporary SwiftData stores; Fixtures/Stores/
  VocabularyAppUITests/         minimal smoke suite
/packages/LearningCore/
  AGENT-RULES.md, NOTES.md, Package.swift
  Sources/LearningCore/         contracts, scheduler, queue, allowance, progression, content validation
  Sources/ValidateContentCLI/   `validate-content` executable (Foundation only)
  Tests/LearningCoreTests/      unit, table-driven and scenario tests; Fixtures/
/web/
  AGENT-RULES.md, NOTES.md, PARITY.md
  src/core, src/services, src/persistence, src/ui
  tests/
/content/
  vocabulary/manifest.json, vocabulary/entries.json
  review/review-log.json, review/CHECKLIST.md, review/sign-off/<contentVersion>.md
  history/known-ids.json
  sources/                      frequency source, version, licence, attribution, filtering log (ADR 0003)
  PROVENANCE.md
/scripts/                       toolchain.env and developer commands (section 4.9)
/.github/workflows/             ci.yml, release.yml (M4)
```
No backend, server, database service or container stack. The personal web companion lives in `/web/` ([ADR 0019](decisions/0019-web-companion.md)).

### 4.2 Layers and dependency direction
```mermaid
flowchart TD
  UI["UI: SwiftUI views and view models"] --> Services["Application services"]
  Services --> Core["LearningCore: pure Swift"]
  Services --> Persistence["Persistence: SwiftData"]
  Services --> ContentBundle["Bundled content JSON"]
  Persistence --> Core
```
- Views hold view state only and call services. Views never touch SwiftData or LearningCore scheduling directly.
- Services own transactions, the session lifecycle and content loading. They are the only callers of persistence writes.
- LearningCore imports Foundation only; no SwiftUI, SwiftData, UIKit, Combine, OSLog or networking.
- Persistence maps records to and from LearningCore value types; no business rules live there.

### 4.3 Rating transaction
```mermaid
sequenceDiagram
  participant CardView
  participant RatingService
  participant LearningCore
  participant Store
  CardView->>RatingService: submitRating(presentationID, rating)
  RatingService->>Store: fetch event by presentationID
  alt already committed
    Store-->>RatingService: recorded event
    RatingService-->>CardView: recorded outcome, no new writes
  else not committed
    RatingService->>LearningCore: proposeRating(snapshot, presentationID, rating, now, calendar)
    LearningCore-->>RatingService: RatingTransition
    RatingService->>Store: insert event, upsert state, update allowance and session, then one save
    Store-->>RatingService: success, or error followed by rollback
    RatingService-->>CardView: committed, or saveFailed with Retry save
  end
```
- One `ModelContext` with autosave off, owned by a single actor so commits are serialised. A transition is written with one `save()`; on error `rollback()` runs and a typed `PersistenceError` is returned.
- Idempotency is an explicit fetch by `presentationID` before insert. Don't rely on `@Attribute(.unique)` to reject duplicates: SwiftData treats unique conflicts as upserts, which would silently overwrite.
- The view keeps the pending rating and `presentationID` while a save is in flight or has failed; Retry save resubmits the same pair.

### 4.4 Time, calendar and identifiers
- `LearningClock` protocol (`now() -> Date`) and a `LocalCalendar` value (wrapping `Calendar` and `TimeZone`) are injected into every LearningCore entry point that needs them.
- Intervals: `dueAt = ratedAt + intervalDays * 86_400 s`, which is elapsed time and ignores DST. Day keys: `localDayKey` = `yyyy-MM-dd` in the injected calendar at rating time; each event also stores `timezoneIdentifier`.
- IDs: entry IDs are opaque content strings; session, presentation and event IDs are UUIDs generated by services (or injected generators in tests).

### 4.5 LearningCore contract surface (defined in M1-T03)
Value types (Codable, Sendable, Equatable): `VocabularyEntry`, `VocabularyManifest`, `ContentCatalog`, `LearningState`, `ReviewEvent`, `Rating` (`forgot`, `struggled`, `knewIt`, `alreadyKnow`), `ReviewContext` (`calibration`, `new`, `scheduled`, `retry`), `SessionState` (all Session contract fields), `SessionKind`, `SessionStatus`, `RevealState`, `LearnerSettings`, `DailyAllowance`, `LearningSnapshot`, `Presentation`, `RatingTransition`, `Progress`, `BandProgressResult`, `CalibrationResult`.

Functions (architecture §3):
- `schedule(state:rating:context:now:) -> LearningState`
- `makeSession(snapshot:now:calendar:) -> MakeSessionResult` (`.session(SessionState, allowanceUpdate)` or `.noEligibleWork(reason)`)
- `nextCard(session:snapshot:now:calendar:) -> NextCardResult` (`.presentation` or `.sessionComplete`)
- `proposeRating(session:snapshot:presentationID:rating:now:calendar:) throws -> RatingTransition`: the pure part of `submitRating`; the service implements the idempotent commit.
- `calculateProgress(snapshot:now:) -> Progress` (introduced, established, due)
- `evaluateBandProgress(snapshot:) -> BandProgressResult` (`.unchanged` or `.nextBand`)
- `evaluateCalibration(events:manifest:) -> CalibrationResult` (starting band)
- `dailyCeiling(recentEvents:) -> Int`

Typed errors: `ContentError` (per-entry and manifest-level cases with readable descriptions), `SessionTransitionError` (unknown presentation, presentation not current, session not active, rating not allowed in context, for example `alreadyKnow` outside calibration). `PersistenceError` lives in the app target.

### 4.6 Persistence records (SwiftData `SchemaV1`, frozen at the end of M1)
All contract fields from architecture §2 exist from SchemaV1, including those first used in M3 (calibration progress, `bandEntryBaselineEventID`), to avoid needless migrations.
| Record | Key | Notes |
|---|---|---|
| `LearningStateRecord` | `entryID` (unique) | Missing record means unseen. |
| `ReviewEventRecord` | `eventID` (unique); `presentationID` checked explicitly | Append-only; never updated or deleted. |
| `SessionRecord` | `id` | At most one with an active status. Arrays and maps are stored as Codable values. |
| `LearnerSettingsRecord` | fixed singleton key | `onboardingComplete`, `activeBand`, `bandEntryBaselineEventID`, calibration progress, `schemaVersion`. |
| `DailyAllowanceRecord` | `localDayKey` (unique) | `timezoneIdentifier`, `allowanceCeiling`, `introducedEntryIDs`. |

- Store location: Application Support, inside the app container, separated by bundle identifier (section 4.8).
- If the store fails to open, show a readable error screen and log a diagnostic. Never delete, move or recreate the store automatically.
- `SchemaMigrationPlan` exists from M1. Each later schema change adds a new `VersionedSchema`, a migration stage and a fixture store test.

### 4.7 Content files
- `content/vocabulary/manifest.json`: `schemaVersion`, `contentVersion` (integer), `entryCount`, `calibrationIDsByBand` (`"1"`, `"2"`, `"3"` → 4 IDs each, ordered easier to harder).
- `content/vocabulary/entries.json`: an array of `VocabularyEntry` objects with every field from architecture §2. Nouns include the article in `displaySpanish`. `frontContext` is Spanish only. English text uses British spelling.
- `content/review/review-log.json`: per entry `entryID`, `contentVersion`, `status` (`pending`, `approved`, `changesRequested`), `reviewer`, `reviewedAt`, `notes`. Kept separate so the entry contract stays as specified.
- `content/review/sign-off/<contentVersion>.md`: the reviewer's explicit release approval (name, date, scope, any known issues).
- `content/sources/SOURCES.md` (written at planning): the pinned frequency list and lemma table with commit, SHA-256, licence and attribution. M1-T05 adds `candidate-pool.csv` (the 10,000 most frequent lemmas with summed counts) and `selection-log.csv` (each candidate removed or labelled `core`, `travel` or `other`, with reasons and any band move). The source files themselves, the pool and the log are development inputs and are not bundled in the app (ADR 0005).
- Every entry is a verb, a noun or a phrase (ADR 0003 as amended by ADR 0013). The validator rejects other parts of speech. Profile thresholds count verbs and nouns; phrases are additional and capped at one third of each band's active entries.
- `content/PROVENANCE.md`: sources, AI-assistance disclosure, licence and obligations. No commercial decks copied.
- The app bundles the `vocabulary/` files unchanged as resources, and the loader validates them with the same LearningCore validator.

### 4.8 Build configurations and data isolation
| Configuration | Bundle identifier | Display name | Use |
|---|---|---|---|
| Debug | `<BUNDLE_ID>.dev` | `<APP_NAME> Dev` | Simulator and development-signed device; fixture data allowed only in temporary stores |
| Release | `<BUNDLE_ID>` | `<APP_NAME>` | Personal beta (TestFlight), and later the App Store |

`MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` are explicit in `project.yml`. The build number is an integer that strictly increases for every uploaded build.

### 4.9 Developer commands (created in M1-T14; CI calls the same scripts)
| Command | Purpose | Runs on |
|---|---|---|
| `scripts/bootstrap.sh` | Check pinned toolchain versions, generate the Xcode project, install the pre-commit hook | macOS |
| `scripts/format.sh [--check]` | `swift-format` format, or lint in strict mode | macOS (Linux if swift-format is available) |
| `scripts/check-core-purity.sh` | Fail if LearningCore sources import SwiftUI, SwiftData, UIKit, Combine or OSLog, or use `Date()`, `Calendar.current` or `TimeZone.current` | any |
| `scripts/validate-content.sh [--profile prototype\|release]` | Content, schema and provenance validation | macOS or Linux |
| `scripts/build-candidate-pool.sh` | Rebuild the lemma candidate pool from the pinned source files (M1-T05) | macOS or Linux |
| `scripts/test-core.sh` | `swift test` for LearningCore | macOS or Linux |
| `scripts/test-ios.sh [--ui]` | Unsigned simulator build, integration tests, and optionally the UI smoke suite; writes `.xcresult` bundles to `build/results/` | macOS |
| `scripts/run-sim.sh` | Build, install and launch the Debug app on the pinned simulator | macOS |
| `scripts/test-web.sh` | Web companion unit tests and production build | any with Node |
| `scripts/run-web.sh` | Local web companion development server on `127.0.0.1:4173` | any with Node |
| `scripts/check.sh` | Run all applicable checks; print PASS, FAIL or NOT RUN (with reason) for each | any |

### 4.10 Test hooks (DEBUG builds only; compiled out of Release)
Launch arguments read in `App/`:
- `-uiTestStore temporary`: use a fresh store in a unique temporary directory.
- `-uiTestStorePath <path>`: reuse a specific temporary store across a relaunch (resume tests).
- `-uiTestNow <ISO-8601>` and `-uiTestTimeZone <identifier>`: fixed clock and calendar.
- `-uiTestFixture <name>`: seed a named fixture. Refused unless the store is temporary, so a real store is never reset.
- `-uiTestFailNextSave`: make the next rating commit fail once.

## 5. Milestones

### Milestone 1 — Complete offline flashcard loop
**Goal:** prove that the core interaction is pleasant and durable. Prove the transaction path before any UI polish.

**Entry conditions:** a Mac with the pinned Xcode. Starter vocabulary is drafted within this milestone.

| ID | Task | Depends on | Done when |
|---|---|---|---|
| M1-T01 | Repository bootstrap: `git init` if absent, `.gitignore` (DerivedData, generated `.xcodeproj`, `.build`, `build/`, `*.xcresult`, user stores outside test fixtures), `scripts/toolchain.env`, `.swift-format`. ADR: XcodeGen project generation. | — | `scripts/bootstrap.sh` prints the pinned versions and exits 0 on this Mac; with a mismatched Xcode it exits non-zero with a clear message. |
| M1-T02 | LearningCore package skeleton: `Package.swift` (pinned Swift tools version, iOS 17 and macOS 14 platforms, library `LearningCore`, executable `validate-content`, test target), `NOTES.md`, `scripts/check-core-purity.sh`. | T01 | `swift build` and `swift test` pass; the purity check passes and fails on a planted forbidden import. |
| M1-T03 | Contracts and typed errors (section 4.5), `LearningClock`, `LocalCalendar`, `LearningSnapshot`. | T02 | Codable round-trip tests pass for every contract type; `LocalCalendar` day-key tests pass across a DST change and two timezones. |
| M1-T04 | `schedule()` for first-rated (new or calibration) and scheduled-review contexts; `SchedulerV1.version = 1`; Established derivation and `establishedAt`. ADR: scheduler sequencing and LearningState field semantics. | T03 | Required cases 1–4 pass; Established becomes true only at interval ≥ 21 and streak ≥ 3. |
| M1-T05 | Content schema and validator (library plus CLI, `--profile prototype`); `scripts/build-candidate-pool.sh` (downloads the two pinned files, fails on a SHA-256 mismatch, sums form counts by lemma, writes `content/sources/candidate-pool.csv`; no new third-party dependency); starter content of 60 entries selected by the ADR 0005 method, all verbs or nouns, travel-weighted (20 per band, 12 calibration IDs, 4 per band, drawn from the first tier of each band); `selection-log.csv`; review log with every entry `pending`; `PROVENANCE.md`; `known-ids.json`; `content/review/CHECKLIST.md`. ADR: content layout and ID policy. | T03 | Validator passes on the starter content; each rule has a failing-fixture test (duplicate ID, missing field, empty translation or example, band outside 1–3, invalid or duplicate rank, incomplete or wrong-band calibration IDs, wrong `entryCount`, missing provenance or licence, deleted known ID, a part of speech other than verb or noun, a repeated lemma without a distinct `frontContext`). `scripts/build-candidate-pool.sh` reproduces the same pool twice and fails when a source file is altered. |
| M1-T06 | M1 session logic: `makeSession` (due snapshot ordered by `dueAt` then `entryID`, limit 20, new items from band 1 by usefulness rank then ID, base cap of 5 per local day), `nextCard` (due, then new), `proposeRating`, `calculateProgress`. | T04 | Unit tests: ordering, the limit of 20, never presenting the same card twice in a row, the base cap across two sessions in one day, and the progress counts. |
| M1-T07 | iOS app project via XcodeGen: app, integration-test and UI-test targets; Debug and Release configurations (section 4.8); LearningCore as a local package; `content/vocabulary/*` as bundle resources; no network entitlements or SDKs. | T01, T02 | `scripts/test-ios.sh` builds unsigned for the pinned simulator; the app launches to a placeholder Home via `scripts/run-sim.sh`. |
| M1-T08 | Persistence `SchemaV1` (section 4.6), migration plan, mappers, store factory with per-configuration location, open-failure screen without deletion. ADR: persistence and transaction approach. | T03, T07 | Integration tests on temporary stores: round trip of every record; data survives reopening with a new `ModelContainer`; a corrupt store file produces a typed error and is left byte-for-byte unchanged. |
| M1-T09 | `ContentService`: load bundled JSON, validate with the shared validator, build the catalogue. Manifest-level errors block content with a readable error screen; invalid entries are excluded and listed in diagnostics; stored progress is never modified. | T05, T07 | Integration tests: valid bundle loads 60 entries; an invalid manifest gives a typed error and the store is unchanged; an invalid entry is excluded and the others remain. |
| M1-T10 | `SessionService` (start, resume, end; one active session) and `RatingService.submitRating` (section 4.3) serialised through one actor; diagnostics through `os.Logger` with no words or answers. | T06, T08, T09 | Integration tests: one commit writes event, state, allowance and session together; sequential and concurrent duplicate submissions give exactly one event; an injected save failure persists nothing and a retry then commits once; a failed or repeated commit never consumes allowance twice (case 10); End session keeps completed reviews and leaves the unanswered card unrated. |
| M1-T11 | UI: Home (Practise, due count, Introduced, Established; specified empty-state copy), Card (front, tap or Show answer to reveal, back content, ratings only after reveal, "n of up to 20", End session always available, buttons disabled while saving, inline save-failure message with Retry save), Summary (unique items, newly introduced, rating counts, neutral message, Done, Practise more when eligible). The answer is not in the view or accessibility hierarchy before reveal. Reduce Motion is respected from the start. | T10 | Manual run-through on the simulator; UI tests in T13. |
| M1-T12 | Resume: persist `revealState` and the current presentation. On launch, show the exact unanswered card with the same `presentationID` and reveal state, with the option to end the session. No auto-rating on reveal, waiting, exit or backgrounding. | T10, T11 | Integration test: the resumed presentation equals the stored one, and rating it commits one event. UI test in T13. |
| M1-T13 | Test hooks (section 4.10) and the UI smoke suite: start a session and rate through to Summary; reveal and rate gating (no rating buttons or English text before reveal, checked through the accessibility hierarchy); a double tap advances the counter by exactly one; save failure shows Retry save and then recovers; reveal, terminate, relaunch, then resume. | T11, T12 | `scripts/test-ios.sh --ui` passes on the pinned simulator. |
| M1-T14 | Scripts (section 4.9) and pre-commit hook; README rewritten as engineer onboarding (prerequisites, toolchain, setup, commands, layout, placeholders, known limitations so far); `ios/NOTES.md`; LearningCore `NOTES.md`; status table updated. | T01–T13 | `scripts/check.sh` reports every applicable check as PASS, or NOT RUN with a reason. |

**Acceptance criteria and their evidence**
| Criterion (implementation.md §2) | Evidence |
|---|---|
| A user can complete a session offline and relaunch without lost progress | UI test (session to Summary, terminate, relaunch, counts unchanged); integration reopen test; manual simulator run with networking disabled on the Mac. The aeroplane-mode test on a physical device is M4. |
| Answer cannot be rated or read by VoiceOver before reveal | UI gating test through the accessibility hierarchy; manual VoiceOver pass on the simulator |
| Repeated taps commit exactly one review | Integration duplicate-submission tests (sequential and concurrent); UI double-tap test |
| Persistence failure is visible and recoverable | Integration failure-injection test; UI Retry save test |
| 60 reviewed entries bundled and schema-validated | `validate-content --profile prototype` passes; review log shows the verb-and-noun core `approved` by `<CONTENT_REVIEWER>`. Until then, mark this criterion Blocked. The bundled set is now 720 entries (600 verbs and nouns plus 120 phrases); review remains outstanding for every entry. |

**Verification commands:** `scripts/bootstrap.sh`, `scripts/check-core-purity.sh`, `scripts/format.sh --check`, `scripts/validate-content.sh --profile prototype`, `scripts/test-core.sh`, `scripts/test-ios.sh --ui`, plus one run on an iOS 17 simulator runtime if installed.

**Risks and mitigations**
| Risk | Mitigation |
|---|---|
| UI polish masks persistence defects | T10 and its integration tests come before T11; failure injection exists before screens. |
| SwiftData unique-attribute upsert silently overwrites | Explicit idempotency fetch by `presentationID`; duplicate tests at concurrency. |
| Swift 6 strict concurrency and non-Sendable `ModelContext` | A single persistence actor; LearningCore values are Sendable; no context crosses actors. |
| SwiftData behaviour differences on iOS 17 | Simple schema (no relationships needed); run integration tests on an iOS 17 runtime; record any gaps. |
| Content drafting quality or review delay | Review checklist; the criterion stays Blocked rather than being marked complete; code work is not blocked. |
| Travel weighting pushes out core verbs needed in any conversation | Keep core verbs (`ser`, `estar`, `tener`, `ir`, `querer`, `poder`, `decir`) in the top ranks; the reviewer confirms the ranking before release. |
| Frequency lists contain function words, pronouns, interjections and inflected forms | Filter to verbs and nouns, map inflections to dictionary forms, and log every removal in `content/sources/`. The validator rejects parts of speech other than verb, noun or phrase, and repeated lemmas without a distinct `frontContext`. |
| Travel words sit low in a subtitle frequency list (`billete` 3,981; `reservar` 13,900) | The pool is 10,000 lemmas and travel-essential items below the cut can be admitted with a logged reason; `core` and `travel` candidates are ordered ahead of `other`; the reviewer confirms the ranking. |
| Sharing the repository, builds or data would trigger CC BY-SA 4.0 obligations | Personal use only; keep the repository private; bundle only drafted entries, never the source list, counts or lemma table; attribution stays in `SOURCES.md`. Revisit ADR 0005 before any sharing. |
| XcodeGen project drift | The project is always regenerated from `project.yml`; the generated project is not committed. |

**Exit evidence:** `scripts/check.sh` summary with date and environment in `ios/NOTES.md`; screenshots of Home, Card (before and after reveal) and Summary; content review status stated precisely.

### Milestone 2 — Adaptive review and controlled new words
**Goal:** make next-card selection useful across repeated days.

| ID | Task | Depends on | Done when |
|---|---|---|---|
| M2-T01 | Complete scheduler v1: retry context (interval, due date, streak and lapses unchanged; event and last rating recorded), Struggled `max(1, floor(prev × 0.5))`, Knew it `min(180, max(3, ceil(prev × 2)))`, Forgot on a scheduled review increments lapses. | M1 | Table-driven tests cover every context and rating pair, including caps (prev 90 → 180, prev 120 → 180, prev 180 → 180), Struggled at prev 1 → 1, and Forgot on an established item → interval 1, streak 0, lapse +1, not Established, `establishedAt` retained. Required cases 2–5 pass. |
| M2-T02 | Due queue: snapshot at session start ordered by `dueAt` then `entryID`; before showing a queued item, re-check that it is still eligible and not retired; items that become due mid-session wait for the next session. | M2-T01 | Unit tests for ordering ties, retirement mid-session, and a mid-session arrival being excluded. |
| M2-T03 | Retry spacing and caps: requests served oldest first; eligible only after 3 other ratings since that item's last appearance; at most 2 retries per item per session; never the same card twice in a row; finish rather than wait when only ineligible retries remain. | M2-T01 | Required case 7 (two intervening ratings ineligible, three eligible); repeated-forgetting test (third Forgot requests nothing further; item remains due on its scheduled date). |
| M2-T04 | Adaptive daily ceiling: the most recent 20 `new` and `scheduled` events, excluding retry and calibration; fewer than 10 → 5; ≥ 10: < 0.60 → 0, 0.60 to < 0.80 → 2, ≥ 0.80 → 5; integer arithmetic; the stored ceiling for the day only falls; remaining = max(0, ceiling − distinct introduced today). | M2-T01 | Required case 8; boundary tests at exactly 6/10, 8/10, 12/20, 16/20 and just below each; the minimum persists within a day; a new day resets (case 9). |
| M2-T05 | Backlog rule: more than 20 due at session start → session new allowance 0, derived from the snapshot size. | M2-T02 | 20 due allows new items; 21 due introduces zero. |
| M2-T06 | Session limits and completion: 20 rated presentations including repeats; end on exhaustion; `noEligibleWork` when nothing is due and remaining allowance is 0; "Practise more" eligibility on Summary. | M2-T03, M2-T04, M2-T05 | Required case 6 (19 → 20 → complete, never a 21st); 30 due → first session rates 20 and the remaining 10 stay due. |
| M2-T07 | Accurate counters and Home states (section 3.1 item 2); retired and orphaned entries excluded. ADRs: Home states; counting rules. | M2-T06 | Unit tests for each Home state; Established count follows the derived rule after a lapse. |
| M2-T08 | Service integration: session start computes the ceiling and updates DailyAllowance atomically; each new introduction updates the allowance in the rating transaction; handling of midnight crossings and timezone changes (section 3.2). ADR: allowance across midnight and timezones. | M2-T04, M2-T06 | Integration tests: three sessions in one day never exceed the ceiling; a session crossing midnight uses the new day's allowance for later introductions; a timezone change doesn't move any `dueAt`; DST in Europe/London leaves due dates exactly N × 24 h after the rating (case 9). |
| M2-T09 | Deterministic scenario tests with an injected clock: a multi-day learner history (14 days), a missed month (backlog, sessions of 20, carry-forward), repeated forgetting, no due items. | M2-T08 | All scenarios pass deterministically (run three times with the same result). |
| M2-T10 | UI: Home "today's practice is complete" state and disabled Practise; UI test for no eligible work using a fixture with nothing due and allowance 0. Update the notes and the status table. | M2-T07 | `scripts/test-ios.sh --ui` passes, including the new test. |

**Acceptance criteria and their evidence**
| Criterion (implementation.md §3) | Evidence |
|---|---|
| First Knew it schedules three days; next scheduled Knew it schedules six | Cases 1 and 2; scenario test through `RatingService` |
| Forgot on an established item resets the interval to one day; Established becomes false | M2-T01 table test; `calculateProgress` test |
| Same-session retry success never increases the long-term interval | Case 5; retry-context table rows |
| With 21 due items, the session introduces zero new entries | M2-T05 test; missed-month scenario |
| Multiple sessions cannot exceed the daily new-item allowance | M2-T08 integration test; case 10 |
| Sessions end at 20 ratings or exhaustion; overdue work carries forward | Case 6; M2-T06 carry-forward test |

**Verification commands:** as in M1, plus a scenario test run, with the test count recorded.

**Risks and mitigations**
| Risk | Mitigation |
|---|---|
| Over-expansion from retry success | Retry context never changes interval, due date or streak; dedicated table rows; scenario assertions on intervals. |
| Duplicate records | Explicit idempotency; allowance `introducedEntryIDs` treated as a set; duplicate tests re-run with M2 logic. |
| Midnight boundaries and DST | Injected calendar; tests at 23:59:59 and 00:00:00 local, and across both London DST changes. |
| Floating-point ratio errors | Integer comparisons; exact-boundary tests. |

**Exit evidence:** test summaries; Home screenshots in each state; notes updated.

### Milestone 3 — Starting level and vocabulary progression
**Goal:** start at an appropriate level and increase difficulty without abandoning foundations.

| ID | Task | Depends on | Done when |
|---|---|---|---|
| M3-T01 | Onboarding: ask once, "How much Spanish do you know?", with Beginner and Know some Spanish. Beginner: `activeBand = 1`, onboarding complete, no calibration. | M2 | UI flow; integration test showing Beginner creates no learning states. |
| M3-T02 | Calibration session (`kind = calibration`): the 12 manifest IDs ordered band 1 → 3; normal reveal; Already know before reveal (ADR 0001); after reveal, Don't know, Struggled and Knew it; Don't know stored as Forgot with a one-day schedule and no same-session retry (ADR 0017); ratings in the `calibration` context; no allowance consumed; counter "n of 12"; calibration progress in LearnerSettings; resumable. | M3-T01 | Integration tests: every rated calibration item gets a normal schedule; Already know schedules like Knew it; an all-unknown check ends after 12 cards; resume after termination returns to the exact card; DailyAllowance is unchanged. |
| M3-T03 | "Skip and start simple", available throughout calibration: end the calibration session, keep completed ratings and schedules, `activeBand = 1`, onboarding complete. | M3-T02 | Integration test: 5 rated cards then skip → 5 states, band 1, no other states. |
| M3-T04 | `evaluateCalibration`: band 3 if ≥ 3/4 Knew it (or Already know) in both band 1 and band 2; otherwise band 2 if ≥ 3/4 in band 1; otherwise band 1. Skipped or incomplete bands don't qualify; band-3 cards never affect the result; only first ratings count. Set the baseline at completion. | M3-T02 | Table tests covering every threshold edge (2/4 vs 3/4 per band, incomplete bands, retries ignored, Already know counted). |
| M3-T05 | `evaluateBandProgress` at session start: ≥ 30 introduced in the current band; ≥ 20 current-band entries currently Established; the latest 30 `scheduled` events for current-band items after the baseline have ≥ 24 Knew it; those 30 span ≥ 7 × 24 h. Promote by one band (maximum 3); reset the baseline; keep schedules; no demotion. ADR: evaluation timing and baseline ordering. | M3-T04 | A fixture with an advanced clock promotes exactly at the thresholds; separate failing tests for 29 introduced, 19 Established, 23/30 Knew it, only 29 events, a span of 7 days minus 1 s, and events before the baseline; band 3 never promotes further. Production thresholds are never weakened for tests. |
| M3-T06 | New-item selection with `activeBand > 1`: every fifth new introduction goes to the lowest lower band that still has unseen entries, otherwise to `activeBand`; if the chosen band is exhausted, use the lowest unlocked band with unseen entries; never unlock a higher band because content is missing. | M3-T05 | Tests: introductions 5, 10, 15 come from a lower band; fallback when the lower bands are exhausted; when every unlocked band is exhausted, no new items even though higher-band content exists. |
| M3-T07 | Content merge and retirement: catalogue merged by stable ID; a correction under the same ID keeps the schedule; retired entries never enter queues, including mid-session; history and states retained; the validator rejects deleted known IDs. ADR: content update policy. | M2 | Case 11 (both halves) as integration tests with two bundled-content fixtures; validator test for a deleted ID. |
| M3-T08 | Expand content to 600 verb and noun entries (200 active per band, ADR 0003, travel-weighted per ADR 0004) plus 120 phrases (40 per band, ADR 0013 and ADR 0014: fixed travel formulae and verb-form chunks, phrase IDs `ph-`, phrases at most one third of each band's active entries) with manifest, provenance and review log; `--profile release` counts; review in batches per band. | M1-T05 | `validate-content --profile prototype` passes on 720 entries; the release profile reports exactly which entries are still unapproved; `PhraseClassTests` pass (allowed part of speech, ID prefix, normalised duplicates, lemma rule exemption, calibration exclusion, mix cap at 66 of 200 passing and 67 failing). |
| M3-T09 | Scenario tests: a promoted user still gets due band-1 reviews; exhausted band; full content exhaustion (graceful Home state, due reviews continue, no generation or network). | M3-T06, M3-T07 | All scenarios pass deterministically. |
| M3-T10 | UI smoke test: onboarding → calibration (including Already know) → Home → completed practice session; resume during calibration. Update the notes, README content section and status table. | M3-T01–T09 | `scripts/test-ios.sh --ui` passes. |

**Acceptance criteria and their evidence**
| Criterion (implementation.md §4) | Evidence |
|---|---|
| Unsampled vocabulary is never automatically marked known | M3-T02 and M3-T03 tests: the number of states equals the number of rated calibration items |
| Calibration can start at band 1, 2 or 3 according to the exact thresholds | M3-T04 table tests; one integration test per outcome |
| Promotion fails if any evidence requirement is missing | M3-T05 negative tests, one per requirement |
| Promoted users continue to receive due reviews from lower bands | M3-T09 scenario |
| Exhausted content has a graceful state; no generation or network dependency | M3-T09 scenario; Home state test; no networking code in the app (searched with `rg`) |
| Content expanded to 600 reviewed entries | Validator output on 720 entries (600 verbs and nouns plus 120 phrases); review log fully `approved` by `<CONTENT_REVIEWER>`. Until then, mark this criterion Blocked. |

**Risks and mitigations**
| Risk | Mitigation |
|---|---|
| Content quality across 600 entries | Review checklist; batch review per band; the release profile blocks unapproved entries. |
| False confidence from a short calibration | A neutral explanatory line on the onboarding or calibration screen saying this is a starting point, not a CEFR assessment (product §4, implementation §4). No larger assessment is added. |
| Promotion logic subtly wrong | One negative test per requirement; injected clock; thresholds as named constants. |
| Content correction losing progress | Merge by ID; correction fixtures; known-ID history. |

**Exit evidence:** test summaries; validator report; a review status table per band.

### Milestone 4 — Reliable personal TestFlight release
**Goal:** deliver a small, usable app.

| ID | Task | Depends on | Done when |
|---|---|---|---|
| M4-T01 | Accessibility pass: VoiceOver labels and order, answer hidden before reveal, Dynamic Type up to the largest accessibility size without truncating meaning, light and dark appearance, Reduce Motion (no flip animation), minimum 44-point targets, no meaning carried by colour alone; `XCUIApplication.performAccessibilityAudit()` in the UI suite. | M3 | Audit passes or each exception is documented; manual checklist recorded in `ios/NOTES.md`. |
| M4-T02 | App lifecycle: backgrounding, foregrounding, termination during reveal and during save; no auto-rating; relaunch resume. | M3 | Integration and UI tests; termination during save leaves all or nothing. |
| M4-T03 | Migration validation: committed fixture store files for every frozen schema version (synthetic data only); open and migrate them with the current build; also check that a content-version upgrade keeps progress. | M3 | Migration tests pass for each prior schema; a fixture-generation script is documented. |
| M4-T04 | Timezone and DST coverage audit across LearningCore and integration tests (both London DST changes, travel east and west, a date-line jump). | M3 | The coverage list in `packages/LearningCore/NOTES.md` maps each case to a test. |
| M4-T05 | GitHub Actions `ci.yml` on pull requests and the default branch, with the four required checks (content validation; `swift-format` lint; LearningCore tests; unsigned simulator build, integration and UI smoke tests) on a pinned macOS image and Xcode; caches keyed by toolchain and `Package.resolved`; `.xcresult` and diagnostics uploaded with 14-day retention; no user stores. Branch protection once permissions allow. ADR: CI runner and pinning. | M3; remote | A green run on a pull request, linked. If there's no remote or no Xcode 27 runner, record it as Blocked (section 3.3). |
| M4-T06 | `release.yml` (`workflow_dispatch` only): signed archive, export and TestFlight upload using CI secrets; checks that version and build numbers increase; never triggered by pull requests. Includes `ExportOptions` with placeholders. ADR: signing and release. | M4-T05 | Workflow lint passes; a dry run without secrets fails early with a clear "missing credentials" message. |
| M4-T07 | Privacy: `PrivacyInfo.xcprivacy` matching actual API use (avoid UserDefaults or declare it); App Store privacy answer "Data Not Collected"; log audit showing no words, answers or history are logged; README section on data location, no app-managed sync or recovery, and the device-backup caveat; beta feedback through TestFlight feedback and user-provided platform crash reports only (no third-party telemetry). | M3 | `rg` audit of logging calls; a privacy section in README. |
| M4-T08 | README completed for handover (infrastructure §7): prerequisites, setup, exact commands, layout, content preparation and validation, where the scheduling rules live, migration policy, CI, signing, release procedure, known limitations, exact dependency versions and licences (XcodeGen MIT, development only; swift-format Apache 2.0, bundled with Xcode) and the content data sources and licences (FrequencyWords CC BY-SA 4.0 with OpenSubtitles credit; lemmatization-lists ODbL 1.0, development only), copied from `content/sources/SOURCES.md`. | M4-T05–T07 | Fresh-engineer dry run: a clean clone in a new directory, following README only, reaches a green `scripts/check.sh` and a launched simulator app. Record who did it and when. |
| M4-T09 | Content release sign-off: every active entry `approved`, including travel relevance; every entry's `licence` is `CC BY-SA 4.0` (ADR 0005); `content/review/sign-off/<contentVersion>.md` signed by `<CONTENT_REVIEWER>`. | M3-T08; reviewer | `validate-content --profile release` passes. |
| M4-T10 | Physical-device smoke test: development-signed or TestFlight build; aeroplane-mode cold launch; complete session; relaunch with progress retained; VoiceOver spot check. | M4-T01–T03; device | Checklist with device model, iOS version, build number and date in `ios/NOTES.md`. |
| M4-T11 | TestFlight upload when credentials are supplied. Report upload and processing status separately from local build success; make no App Store readiness claim. | M4-T06, M4-T09, M4-T10; credentials | Upload recorded with the build number, or recorded as Blocked: missing credentials. |

**Acceptance criteria and their evidence**
| Criterion (implementation.md §5) | Evidence |
|---|---|
| Aeroplane-mode cold launch and complete session succeed on a real device | M4-T10 checklist |
| Relaunch, interrupted save, timezone and DST changes, and previous-version migration are covered | M4-T02, M4-T03 and M4-T04 tests |
| A fresh engineer can run and test the app from README instructions | M4-T08 dry-run record |
| Release vocabulary has explicit review sign-off | M4-T09 sign-off file |
| TestFlight upload reported separately from local build success | M4-T11 record |

**Pre-beta checklist (infrastructure §5):** tests pass; release vocabulary approved; migration validated; physical-device smoke test complete; privacy disclosures match actual behaviour.

**Risks and mitigations**
| Risk | Mitigation |
|---|---|
| Signing or account setup | Treated as a release blocker only; reported precisely; no architecture change. |
| Unreviewed vocabulary | The release profile fails; sign-off required; never bypassed. |
| Hosted runners lacking the pinned Xcode | Record as Blocked with options in an ADR; never silently use another Xcode. |
| Privacy manifest rejected at upload | Keep required-reason API use minimal; validate the archive before upload. |

## 6. Traceability

### 6.1 Required scheduling cases (implementation.md §6)
| # | Case | Test (suggested name) | Milestone |
|---|---|---|---|
| 1 | Unseen + Knew it at T → due T + 3 days | `SchedulerV1Tests.firstKnewIt_dueInThreeDays` | M1 |
| 2 | Scheduled interval 3 + Knew it → interval 6 | `SchedulerV1Tests.scheduledKnewIt_doublesInterval` | M1, M2 |
| 3 | Scheduled interval 21 + Struggled → interval 10, streak 0 | `SchedulerV1Tests.scheduledStruggled_halvesFloor` | M1, M2 |
| 4 | Scheduled interval 21 + Forgot → interval 1, streak 0, one lapse | `SchedulerV1Tests.scheduledForgot_resetsAndLapses` | M1, M2 |
| 5 | Retry after Forgot + Knew it → unchanged one-day schedule | `SchedulerV1Tests.retryKnewIt_keepsSchedule` | M2 |
| 6 | 19/20 and 20/20 presentations never produce a 21st rating | `SessionLimitTests.neverExceedsTwentyRatings` | M2 |
| 7 | Retry with two intervening ratings ineligible; three eligible | `RetrySpacingTests.eligibleAfterThreeOtherRatings` | M2 |
| 8 | Nine qualifying ratings keep the default ceiling; ten at 50% set zero | `DailyCeilingTests.tenEventsAtFiftyPercent_zero` | M2 |
| 9 | New local day resets allowance; DST doesn't alter elapsed intervals | `DailyAllowanceTests.newDayResets`, `SchedulerV1Tests.dstDoesNotShiftDue` | M2 |
| 10 | Failed or repeated commit never consumes allowance twice | `RatingServiceIntegrationTests.failedAndDuplicateCommit_allowanceOnce` | M1, M2 |
| 11 | Correction with the same ID preserves schedule; retired item stops appearing | `ContentMergeIntegrationTests.correctionKeepsSchedule`, `retiredExcluded` | M3 |

### 6.2 Product acceptance (product.md §8)
| Behaviour | Proven by |
|---|---|
| Full session in aeroplane mode on an installed app | M4-T10 |
| Remembers progress after relaunch | M1-T12 and M1-T13; M4-T02 |
| Reintroduces a forgotten item | M2-T03 retry tests; M2-T09 multi-day scenario (due again after 1 day) |
| Schedules known items further away | Cases 1 and 2; M2-T01 table |
| Introduces controlled new vocabulary | M2-T04, M2-T05, M2-T08 |
| Moves to harder vocabulary after the defined evidence threshold | M3-T05, M3-T09 |
| Five-minute experience goal | Manual evaluation by Matt after M4; recorded as feedback, not a test |

### 6.3 Test strategy coverage (implementation.md §6)
- LearningCore unit tests: M1-T04, M2-T01, M2-T03, M2-T04, M3-T04, M3-T05.
- Scenario tests: M2-T09 (multi-day, missed month, repeated forgetting, no due items), M3-T09 (exhausted band, full exhaustion).
- Integration tests: M1-T08, M1-T10, M1-T12 (transaction, duplicates, crash and relaunch), M3-T07 (content merge), M4-T03 (migration).
- UI tests: M1-T13 (gating, resume), M2-T10 (no eligible work), M3-T10 (onboarding to completed session).
- Content validation: M1-T05, M3-T08, M4-T09.
- Manual checks: M4-T01, M4-T10.

## 7. Planned ADRs
Number ADRs sequentially in `spec/decisions/` when written; the IDs below are provisional apart from 0001 to 0005.
| ADR | Decision | Written at |
|---|---|---|
| 0001 | "Already know": before reveal, calibration only, counts as Knew it (decided) | Planning |
| 0002 | Content drafting with AI assistance and review by a named reviewer (decided) | Planning |
| 0003 | Content limited to verbs and nouns from a conversational frequency list, with licence checks (decided; amended by 0013) | Planning |
| 0013 | Fixed travel phrases as a second content class, `partOfSpeech` `phrase`, capped at one third of each band (accepted 27 Nov 2026) | Planning |
| 0014 | Conversational chunks for high-frequency verb forms, taught as phrases, not conjugation tables (accepted 27 Nov 2026) | Planning |
| 0004 | Product focus on conversational Spanish for travel; travel-weighted ranking (decided) | Planning |
| — | XcodeGen project generation; generated project not committed | M1-T01 |
| — | Scheduler v1 split across M1 and M2; LearningState field semantics | M1-T04 |
| 0005 | Frequency source (FrequencyWords es 2018 plus the lemma table) and selection method (decided) | Planning |
| — | Content layout, opaque IDs, entry `contentVersion`, `entryCount` with retired entries, known-ID history | M1-T05 |
| — | Persistence: SwiftData SchemaV1, single-save transaction, explicit idempotency, no store recreation | M1-T08 |
| — | DEBUG-only launch-argument test hooks | M1-T13 |
| — | Home states and copy | M2-T07 |
| 0015 | Allowance across midnight and timezone changes | M2-T08 |
| 0011 | Calibration session length, retries and counter (recorded with Home states; retries replaced by 0017) | M3-T02 |
| 0017 | Calibration Don't know, and no same-session retries | 24 Dec 2026, after device use |
| 0018 | Start over clears stored progress | 24 Dec 2026, owner request |
| 0019 | Personal web companion kept in line with the Swift app | 25 Dec 2026, owner request |
| 0020 | Publish the web companion on GitHub Pages under CC BY-SA 4.0 | 25 Dec 2026, owner request |
| 0021 | Unlimited daily practice, up to five new items per session | 26 Dec 2026, owner decision |
| 0016 | Band evaluation timing, baseline ordering, and content update policy | M3-T05, M3-T07 |
| — | CI runner and toolchain pinning | M4-T05 |
| — | Signing and release workflow | M4-T06 |
