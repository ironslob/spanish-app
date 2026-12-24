# iOS module rules
Scope: everything under `/ios/`, which covers the app target, application services, persistence, integration tests and UI tests. Read [/AGENT-RULES.md](../AGENT-RULES.md) first. The specs win over these rules.

## 1. Layers
- **UI** (`VocabularyApp/UI/`): SwiftUI views and thin view models holding view state only. No SwiftData imports, no scheduling or selection logic, no direct persistence writes.
- **Application services** (`VocabularyApp/Services/`): session lifecycle, rating transactions, content loading, onboarding. They call LearningCore for every decision and persistence for every write.
- **Persistence** (`VocabularyApp/Persistence/`): SwiftData `VersionedSchema` types, migration plan, record-to-value mappers and store factory. No business rules.
- **LearningCore** is a local package dependency. Don't duplicate its rules in the app; if logic is missing, add it to LearningCore with tests.
- Inject the clock, calendar, ID generators and store into services. Don't call `Date()` or `Calendar.current` in services or views; use the injected dependencies.

## 2. Rating transaction (architecture §3 and §7)
- `submitRating(presentationID, rating)` first fetches any existing event with that `presentationID`. If one exists, return the recorded outcome and write nothing.
- Otherwise get the `RatingTransition` from LearningCore, then write the event, learning state, daily allowance and session in one `ModelContext.save()`. On any error, `rollback()` and return a typed `PersistenceError`.
- Never rely on `@Attribute(.unique)` for duplicate protection: SwiftData performs upserts on unique conflicts.
- All writes go through one persistence actor, so commits are serialised. Autosave is off.
- Save before advancing to the next card. While a save is in flight, disable every rating control. If the save fails, keep the card visible with a Retry save action that resubmits the same `presentationID` and rating. Never silently drop a rating.
- Never auto-rate on reveal, waiting, exit, backgrounding or termination. Ending a session keeps completed reviews and leaves the current card unrated.

## 3. Sessions and resume
- Only one active session. Persist the current `presentationID`, `entryID` and `revealState` so that relaunch shows the exact unanswered card in the same reveal state.
- On relaunch, offer to resume or end the active session.
- Unrated exposures never consume new-word allowance.

## 4. Screens and copy
- **Home:** Practise, due count, Introduced count, Established count. States and copy follow [build-plan §3.1](../spec/build-plan.md#31-contradictions-and-sequencing-conflicts-resolved-here). The empty-state copy is exactly "Nothing due. Come back later or learn a few new words." Start over asks for confirmation, then clears stored progress and returns to onboarding (ADR 0018).
- **Card:**
  - Front: Spanish display form (with article where applicable) and an optional Spanish `frontContext`.
  - Reveal by tapping the card or the Show answer button.
  - Back: primary English meaning, useful alternatives, a Spanish example with its English translation, and a regional note only where present.
  - Forgot, Struggled and Knew it appear only after reveal. Calibration cards show Already know before reveal (ADR 0001) and, after reveal, Don't know, Struggled and Knew it. Don't know is the Forgot rating (ADR 0017).
  - Counter in the form "7 of up to 20" ("n of 12" for calibration). End session is always available.
- **Summary:** unique items practised (repeats don't add), newly introduced, rating counts, a neutral completion message, Done, and Practise more only when eligible work remains. Labels say "items", because a card may be a verb, a noun or a phrase.
- **Onboarding (M3):** "How much Spanish do you know?" with Beginner and Know some Spanish; "Skip and start simple" during calibration.
- Use British English. Tone is neutral: no streaks, scores, guilt, overdue pressure or "mastered". Calibration is not presented as a CEFR assessment.

## 5. Accessibility (architecture §8)
- The English answer must not be in the view or accessibility hierarchy before reveal. Render the back conditionally rather than hiding it with opacity, and don't put English in any label, hint or value on the front.
- Support VoiceOver (logical order, clear labels for the card and buttons), Dynamic Type up to the largest accessibility sizes (scroll rather than truncate), light and dark appearance, and Reduce Motion (no flip animation; use a simple transition or none).
- Use native controls with a minimum 44 × 44-point hit area. Never convey meaning by colour alone; every rating button has a text label.
- Include `performAccessibilityAudit()` in the UI suite by M4.

## 6. Persistence and migrations
- Every contract entity and field exists from `SchemaV1`. Freeze SchemaV1 at the end of M1.
- Any later model change requires a new `VersionedSchema`, a migration stage, a committed fixture store (synthetic data) and a migration test.
- Separate stores by bundle identifier: Debug `<BUNDLE_ID>.dev`, Release `<BUNDLE_ID>`.
- If the store fails to open, show a readable error and log a diagnostic. Never delete, move or recreate the store automatically. A confirmed Start over deletes learning records inside the open store; it does not remove the store file.
- Content loading never writes to stored progress. Invalid bundled content blocks the affected content with a readable error.

## 7. Privacy and diagnostics
- No network calls, URL sessions, analytics, advertising identifiers, account identifiers or third-party SDKs.
- Use `os.Logger` with structured, private-by-default messages. Never log Spanish or English terms, answers, ratings tied to entries, or learning history.
- `PrivacyInfo.xcprivacy` must match actual API use. Avoid required-reason APIs where practical.

## 8. Testing
- Integration tests (`VocabularyAppTests/`) go through application services against real SwiftData stores in a unique temporary directory per test. They never use the simulator's real app store.
- UI tests (`VocabularyAppUITests/`) form a minimal smoke suite. Required scenarios: start a session and complete it to Summary; reveal and rating gating; double-tap commits once; save failure then Retry save; resume after termination; no eligible work (M2); onboarding to completed session (M3).
- Use the DEBUG-only launch arguments for test hooks (`-uiTestStore`, `-uiTestStorePath`, `-uiTestNow`, `-uiTestTimeZone`, `-uiTestFixture`, `-uiTestFailNextSave`). They must be compiled out of Release builds, and fixture seeding is refused unless the store is temporary.
- Run on the pinned simulator from `scripts/toolchain.env`; resolve device identifiers with `xcrun simctl`. Run on an iOS 17 runtime when one is available, and record it as NOT RUN otherwise.

## 9. Project and build
- `ios/project.yml` is the source of truth. Regenerate the project with `scripts/bootstrap.sh`, and don't hand-edit or commit the generated `.xcodeproj`.
- Keep version and build numbers explicit in `project.yml`, and increase the build number for every upload.
- Signing settings and credentials never go in source. Unsigned simulator builds must work without any credentials.

## 10. Notes
Record material behaviour changes, decisions and validation evidence (command, date, Xcode, simulator, result) in [ios/NOTES.md](NOTES.md). Create the file in M1.
