# iOS notes
App target `VocabularyApp` (SwiftUI, SwiftData, iOS 17.0 minimum), integration tests `VocabularyAppTests` (XCTest, hosted), UI smoke suite `VocabularyAppUITests` (XCUITest). The project is generated from `project.yml` (ADR 0006).

## Layout
| Path | Role |
|---|---|
| `VocabularyApp/App/` | entry point, composition root (`AppComposition`), DEBUG-only `TestHooks` |
| `VocabularyApp/Services/` | `LearningService` (session lifecycle, onboarding, rating transaction), `ContentService`, clocks |
| `VocabularyApp/Persistence/` | SwiftData `SchemaV1`, `LearningStore` protocol, `SwiftDataLearningStore` actor, `StoreFactory` |
| `VocabularyApp/UI/` | `FlowModel`, `CardViewModel`, views, button styles |
| `VocabularyApp/Resources/` | `PrivacyInfo.xcprivacy` (no tracking, no collected data, no required-reason APIs declared) |

Vocabulary JSON is bundled from `../content/vocabulary` unchanged.

## Decisions
ADRs 0006 (XcodeGen), 0009 (persistence), 0010 (test hooks), 0011 (Home states, calibration), 0012 (simulator pin), 0017 (calibration Don't know, no retries), 0018 (Start over), 0021 (unlimited daily practice, up to five new items per session).

## Behaviour worth knowing
- `LearningService` is an actor and so is the store; duplicate submissions for one presentation produce one event.
- Rating before reveal is rejected by LearningCore (`answerNotRevealed`) and the buttons don't exist before reveal.
- The English answer is rendered only after reveal (the view is conditional, not hidden) and the front exposes no English.
- Colour: custom button styles keep contrast in the accessibility audit; text uses primary colour only.
- The app has no network code (`rg` for `URLSession|NWConnection|URLRequest|CFNetwork|WKWebView|import Network` finds nothing).
- The quick check is 12 cards. After reveal the miss button says Don't know, stored as Forgot, and the check does not bring that card back in the same session (ADR 0017).
- Start over, after confirmation, deletes every learning record and returns Home to the starting questions. The store file stays in place (ADR 0018).
- No app icon or launch artwork has been made. The display name is still the placeholder `Vocabulary`. Signing uses team `547PA5L58A` (the Courtlet Individual team) and temporary bundle id `com.codebrewery.vocabulary` (Debug appends `.dev`). `Signing.xcconfig` stays gitignored; bootstrap copies those values from the example.

## Evidence
Environment for all rows: macOS 27.2, Xcode 27.2 (27B52), Swift 6.4.2, simulator iPhone 17 on **iOS 26.5**, unsigned build (ADR 0012), 26 and 27 Nov 2026.
| Command | Result |
|---|---|
| `scripts/bootstrap.sh` | PASS (toolchain matches pins; project generated; hook installed) |
| `xcodebuild … -configuration Release build` (generic simulator) | PASS; the Release binary contains no `uiTest` strings, the Debug binary does |
| `scripts/test-ios.sh` (integration) | PASS: 22 tests on 26 Nov; PASS: 29 tests on 27 Nov (adds `AllowanceAndContentTests`, 7 tests) |
| `scripts/test-ios.sh --ui` (UI smoke) | PASS: 12 tests, including `performAccessibilityAudit` on Home, the card front and the card back (26 Nov); re-run on 27 Nov with the 600-entry content, still 12 PASS |
| `scripts/run-sim.sh` plus screenshots | App launches to Home; card front and back screenshots viewed |
| `scripts/check.sh --ui` | see the status table in `spec/build-plan.md` |

## Evidence: device signing (28 Nov 2026)
`xcodebuild -scheme VocabularyApp -configuration Debug -destination 'generic/platform=iOS' -allowProvisioningUpdates build` → **BUILD SUCCEEDED**. Signed with `Apple Development: Matthew Wilson (8X57W5C8XU)`, `TeamIdentifier=547PA5L58A`, identifier `com.codebrewery.vocabulary.dev`, profile `iOS Team Provisioning Profile: *` (the team wildcard, not Courtlet's `com.codebrewery.padelscore` profile).

## Not run
- iOS 27.0 simulator (runtime not mounted on this Mac) and any iOS 17 runtime (not installed).
- Install and launch on a physical iPhone, TestFlight, CI (Milestone 4). Signing for a generic iOS device build is done (see above).
- Manual VoiceOver, Reduce Motion, landscape, iPad and dark-mode passes. Only the automated audit and the default light appearance on iPhone were exercised. Dynamic Type above the default size was checked only by the audit.
- Migration tests: SchemaV1 is the only schema, so there is nothing to migrate yet.

## Evidence: phrase class (27 Nov 2026)
- `scripts/test-ios.sh`: integration 29 tests PASS on 720 entries (600 verbs and nouns plus 120 phrases); `ContentServiceTests` expects 720 active entries (719 when one is excluded) and the allowed parts of speech `verb`, `noun`, `phrase`.
- `scripts/test-ios.sh --ui`: UI 12 tests PASS.

## Evidence: calibration Don't know (24 Dec 2026)
- LearningCore tests for the 12-card check: see `packages/LearningCore/NOTES.md`.
- iOS integration and UI tests, including the Don't know label on a calibration card: NOT RUN (Linux host).

## Evidence: Start over (24 Dec 2026)
- Integration tests clear a practised store, relaunch to onboarding, and start again as Beginner. A UI smoke test cancels once, then confirms and checks that Introduced returns to 0.
- Linux `scripts/check.sh` on 24 Dec 2026: core purity PASS; format PASS (40 files); LearningCore 108 tests PASS; prototype validation PASS. iOS build, integration tests and UI tests: NOT RUN (Linux host).

## Evidence: specification alignment (24 Dec 2026)
- Summary and exhausted-Home copy now say "items", because a card may be a phrase.
- Content-merge tests reload a second JSON fixture. Skip-calibration rates five cards. Calibration integration tests cover starting bands 1 and 2 as well as band 3.
- iOS build, integration tests and UI tests for these changes: NOT RUN on the Linux alignment host. Previous Mac evidence above still stands for the earlier build.

## Evidence: unlimited daily practice (26 Dec 2026)
- Retired Home's "Today's practice is complete" state (`allowanceUsedToday`), updated `LearningService.startPractice` for `MakeSessionResult.session(SessionState)`, replaced the `allowanceUsed` UI-test fixture with `allIntroduced`, and updated integration and UI tests for back-to-back sessions on the same day (ADR 0021). `SchemaV1` (`DailyAllowanceRecord`) is unchanged.
- iOS build, integration tests and UI tests: NOT RUN (Linux host; needs macOS, XcodeGen and simulator).
