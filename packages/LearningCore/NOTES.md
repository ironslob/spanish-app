# LearningCore notes
Pure Swift (Foundation only): contracts, scheduler v1, queue, allowance, progression, calibration and content validation. No SwiftUI, SwiftData, UIKit, Combine or OSLog; no `Date()`, `Calendar.current` or `TimeZone.current` (enforced by `scripts/check-core-purity.sh`). The system clock lives in the app target.

## Layout
| File | Contents |
|---|---|
| `Time.swift` | `LearningClock`, `IDGenerating`, `LocalCalendar` (day keys) |
| `Constants.swift` | `SchedulerV1` and `LearningRules` named constants |
| `Content.swift`, `ContentValidation.swift` | entry and manifest contracts, validator, loader |
| `State.swift`, `Session.swift` | persisted value types |
| `Scheduler.swift` | `schedule(entryID:state:rating:context:now:)` |
| `Allowance.swift`, `Queue.swift`, `Transition.swift` | per-session new-item allowance, session creation, `nextCard`, `proposeRating` |
| `Progress.swift` | counters, band evidence and promotion, calibration result |
| `ValidateContentCLI/` | the `validate-content` executable |

## Behaviour worth knowing
- Retry presentations change no interval, due date, streak or lapse count (ADR 0007). `Already know` is accepted only in the calibration context (ADR 0001).
- A calibration Forgot (Don't know in the app) schedules one day and does not request a retry. A calibration session ends after the 12 sample cards, and `nextCard` ignores leftover retry requests from an earlier build (ADR 0017).
- There is no daily cap on practice sessions or new items, and no adaptive 0/2/5 daily ceiling. Each non-backlogged practice session introduces up to `LearningRules.sessionNewItemLimit = 5` distinct new items (counted from committed `new` events in that session); unlimited sessions may be started in one day (ADR 0021). `DailyAllowance` is kept for `SchemaV1` compatibility and logs per-day `introducedEntryIDs` without enforcing a cap.
- Session completion is decided by `nextCard`, not by `proposeRating`. The app persists the completed session in a second write; a crash between the two is safe because resuming runs `nextCard` again.
- `evaluateBandProgress` is called at session start. `bandEvidence` exposes the evidence even when promotion doesn't apply.
- Percent thresholds use integer arithmetic.
- `LearningSnapshot` carries every event. Fine for personal use; revisit at very large event counts.

## Evidence
| Date | Command | Environment | Result |
|---|---|---|---|
| 26 Nov 2026 | `scripts/test-core.sh` | macOS 27.2, Xcode 27.2 (27B52), Swift 6.4.2 | PASS: 94 tests in 13 suites |
| 27 Nov 2026 | `scripts/test-core.sh` (run three times, same result) | same | PASS: 96 tests in 13 suites (adds the 14-day history and promoted-learner scenarios) |
| 26 Nov 2026 | `scripts/check-core-purity.sh` | same | PASS; also fails on a planted `import SwiftUI` and `Date()` (run by hand) |
| 26 Nov 2026 | `scripts/validate-content.sh --profile prototype` | same | PASS: 60 entries, 20 per band, 0 of 60 reviews approved |
| 27 Nov 2026 | `scripts/validate-content.sh --profile prototype` (600 entries) | same | PASS: 600 entries, 200 per band, 0 of 600 reviews approved |
| 27 Nov 2026 | `scripts/validate-content.sh --profile release` | same | FAIL as expected: 600 errors, every entry not approved by a named reviewer (no reviewer for now) |
| 26 Nov 2026 | Mutation spot check (7 constants changed one at a time) | same | 5 of 7 caught by tests. The 2 survivors (ceiling thresholds 79 and 59) are equivalent mutants: with at most 20 events no ratio lies between 0.59 and 0.60 or 0.79 and 0.80 |

## Not covered
- Property-based or fuzz tests. Scheduling cases are table-driven and scenario-driven only.
- Linux execution of the tests was not run; Linux is never evidence for the iOS app.

## Evidence: phrase class (27 Nov 2026)
- `swift test`: 103 tests in 14 suites PASS. New `PhraseClassTests` cover the allowed part-of-speech set, the `ph-` ID prefix, normalised duplicate text, the lemma-rule exemption, calibration exclusion and the one-third mix cap (66 of 200 passes, 67 fails).
- `scripts/validate-content.sh --profile prototype` PASS on 720 entries (240 active per band).
- `scripts/validate-content.sh --profile release` FAILS on 720 unapproved entries only; no mix-cap error (40 of 240 per band).
- `scripts/format.sh --check` OK (40 files).

## Evidence: calibration Don't know (24 Dec 2026)
- `scripts/check-core-purity.sh`: PASS
- `scripts/format.sh --check`: PASS (40 files)
- `scripts/test-core.sh`: PASS, 108 tests in 14 suites. New cases: a calibration miss schedules one day and requests no retry; an all-unknown check ends after 12 cards; an older session with a leftover retry continues with the remaining sample cards only.
- `scripts/validate-content.sh --profile prototype`: PASS on 720 entries
- iOS build, integration and UI tests: NOT RUN (Linux host)

## Evidence: specification alignment (24 Dec 2026, Linux, Swift 6.2)
- Profile thresholds now count verbs and nouns only, so phrases cannot fill the 20 / 200 quota (ADR 0013: phrases are additional).
- Mix-cap test now adds phrases on top of 200 words: 100 extra phrases pass, 101 fail.
- Added scenarios: no due items still introduces new words; exhausted active band falls back without unlocking a higher band.
- `scripts/check-core-purity.sh` PASS; `scripts/test-core.sh` PASS: 106 tests in 14 suites, three scenario runs PASS; `scripts/validate-content.sh --profile prototype` PASS on 720 entries; release profile FAIL on 720 unapproved entries, as expected.
- iOS integration and UI tests: NOT RUN (Linux is not evidence that the app builds).

## Evidence: unlimited daily practice (26 Dec 2026, Linux)
- Removed daily new-word cap, adaptive 0/2/5 ceiling and `NoWorkReason.allowanceUsedToday`; added per-session `sessionNewItemLimit = 5` with unlimited daily sessions (ADR 0021).
- `scripts/check-core-purity.sh`: PASS.
- `scripts/format.sh --check`, `scripts/test-core.sh`, `scripts/validate-content.sh`: NOT RUN (`swift` and `swift-format` are not installed on this Linux host).
- iOS build, integration and UI tests: NOT RUN (Linux host).
