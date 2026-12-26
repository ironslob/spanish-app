# Spanish vocabulary for travel
A native, offline iPhone flashcard app for conversational Spanish for travel, with a personal browser companion that stays in line with the Swift app. Personal use only: no accounts, backend, ads or network access. The specifications in `spec/` are the source of truth. This README is the engineer's way in.

**State:** Milestone 1 is built and passing its automated checks but is Blocked on one criterion: all 60 starter entries still need a Spanish-competent reviewer. Milestones 2 and 3 have their logic and most tests in place. Milestone 4 (CI, signing, TestFlight) has not started. See the status table in [spec/build-plan.md](spec/build-plan.md).

## Prerequisites
Pinned in [scripts/toolchain.env](scripts/toolchain.env) (macOS only for the app):
| Tool | Version |
|---|---|
| Xcode | 27.2 (27B52) |
| Swift | 6.4.2 |
| XcodeGen | 2.46.0 (`brew install xcodegen`, development only) |
| `swift-format` | bundled with Xcode (`xcrun swift-format`) |
| Simulator | iPhone 17 on iOS 26.5 (see [ADR 0012](spec/decisions/0012-simulator-pin-ios-26-5.md)) |

Minimum deployment target is iOS 17.0. LearningCore tests and content validation need only Swift and run on Linux too, but that is never evidence that the app builds. The web companion needs Node 22 and the pinned packages in `web/package.json`.

## Setup and commands
```
scripts/bootstrap.sh              # checks the toolchain, generates ios/VocabularyApp.xcodeproj, installs the pre-commit hook
scripts/check.sh [--ui]           # every applicable check: PASS, FAIL or NOT RUN with a reason
scripts/test-core.sh              # LearningCore tests
scripts/validate-content.sh       # content validation (--profile prototype|release)
scripts/test-ios.sh [--ui]        # unsigned simulator build, integration tests, optionally the UI smoke suite
scripts/run-sim.sh                # build, install and launch the Debug app on the pinned simulator
scripts/format.sh [--check]       # swift-format
scripts/check-core-purity.sh      # LearningCore may not import UI or persistence, or read the ambient clock
scripts/build-candidate-pool.sh   # rebuild the lemma candidate pool from the pinned source files
scripts/test-web.sh               # web companion tests and production build
scripts/run-web.sh                # local web companion at http://127.0.0.1:4173
```
GitHub Pages build: `GITHUB_PAGES=true npm run build` in `web/`. The Pages workflow publishes `web/dist` from `main`.
The UI suite takes about four minutes. `.xcresult` bundles go to `build/results/`.

## Layout
```
spec/                      specifications, build plan, ADRs (spec/decisions)
packages/LearningCore/     pure Swift: scheduler, queue, allowance, progression, calibration, content validation
ios/                       project.yml (XcodeGen), app, integration tests, UI tests
web/                       personal browser companion; see web/PARITY.md for the Swift mapping
content/                   bundled vocabulary, review log, provenance, sources (development inputs)
scripts/                   developer commands and the toolchain pin
```
Where the rules live: scheduling and selection in `packages/LearningCore/Sources/LearningCore/` (`Scheduler.swift`, `Queue.swift`, `Allowance.swift`, `Progress.swift`); transactions in `ios/VocabularyApp/Services/LearningService.swift` and `ios/VocabularyApp/Persistence/`. The web companion ports the same rules under `web/src/`. Module notes: [ios/NOTES.md](ios/NOTES.md), [packages/LearningCore/NOTES.md](packages/LearningCore/NOTES.md), [web/NOTES.md](web/NOTES.md). Agents start at [AGENTS.md](AGENTS.md).

## Content
720 entries in `content/vocabulary/`: 200 verbs and nouns per band (600 in total), plus 120 fixed travel phrases (40 per band, [ADR 0013](spec/decisions/0013-phrases-class.md)). Verbs and nouns were drafted with AI assistance from a pinned frequency list ([ADR 0005](spec/decisions/0005-frequency-source-and-selection-method.md), [content/PROVENANCE.md](content/PROVENANCE.md)); phrases were drafted from travel scenarios. **Every entry is `pending` review.** Treat translations and examples as unchecked until a reviewer signs them off with `content/review/CHECKLIST.md`. The `release` profile fails until there are 200 active verb and noun entries per band, phrases stay within one third of each band, and every entry is approved.

## Data and privacy
iPhone progress is stored on the device in `Application Support/<bundle id>/learning.store` (Debug and Release use different bundle identifiers). The web companion stores its own progress in the browser's IndexedDB database `vocabulary-web`. The two stores do not sync. There is no app-managed backup. The apps make no learning-history network calls and log no words, answers or history. If a store can't be opened the app says so and never deletes or recreates it. Home has Start over, which asks for confirmation and then clears saved progress so the starting questions appear again.

## Placeholders
`APP_DISPLAY_NAME` (`Vocabulary`) in `ios/project.yml` stands in for `<APP_NAME>`. Signing reads `ios/Config/Signing.xcconfig` (gitignored). `scripts/bootstrap.sh` copies `Signing.xcconfig.example` when that file is missing. The example uses the Courtlet Individual team `547PA5L58A` and the temporary bundle id `com.codebrewery.vocabulary` (Debug: `com.codebrewery.vocabulary.dev`). `<REPO_OWNER>` and `<CONTENT_REVIEWER>` are still unset.

## Known limitations
- Not run: iOS 27.0 and iOS 17 simulator runtimes, a physical device, CI, signing, TestFlight, manual VoiceOver, landscape, iPad and dark-mode passes.
- No app icon or launch artwork.
- Calibration "End session" and "Skip and start simple" are the same action (ADR 0011).
- The quick check is 12 cards. After reveal, Don't know records a miss without repeating the card (ADR 0017).
- Pool ranks understate some stem-changing verbs (`content/sources/SOURCES.md` §6).
- The iPhone app remains personal use. Don't publish the iPhone app or its builds without a further owner decision. ADR 0020 allows the web companion and its vocabulary JSON on GitHub Pages, with CC BY-SA 4.0 attribution on Home. That site is public to anyone with the URL. The repository is public.
- The web companion does not share progress with the iPhone app.

## Specification pack
Version 1.0 of the pack, with product.md now at 1.7 after the owner narrowed the app to conversational Spanish for travel, added fixed travel phrases, changed the quick check to end after 12 cards with a Don't know rating, added Start over, added a personal web companion, allowed that companion to be published on GitHub Pages, and removed the daily practice limit in favour of up to five new items per session with unlimited sessions per day (ADRs 0003 to 0005, 0013, 0014 and 0017 to 0021). Architecture.md is at 1.5 to match.
1. spec/product.md: behaviour and scope
2. spec/architecture.md: components, contracts, data and scheduling
3. spec/implementation.md: milestones, tests and acceptance
4. spec/infrastructure.md: repository, CI and delivery

Numeric learning thresholds are explicit initial product defaults, not scientifically validated values. Version them and revise from actual use.

## Cursor prompts
Planning: Read all four files in /spec. Treat their scope and settled decisions as authoritative. Produce /spec/build-plan.md with ordered tasks, dependencies, acceptance criteria, tests and risks for each milestone. Generate the agent rules required by implementation.md. Do not implement the app yet. Surface actual contradictions or blockers, but do not reopen settled decisions or add features. Keep the plan detailed enough for an engineer to take over.

Implementation: Read /AGENT-RULES.md, all four /spec files and /spec/build-plan.md. Implement the next incomplete milestone, including its tests and documentation. Respect module boundaries and scope exclusions. Run the applicable checks; accurately report what passed and what could not run. Record material decisions under /spec/decisions. Do not claim simulator/device verification from a Linux-only environment.
