# LearningCore module rules
Scope: everything under `/packages/LearningCore/`, which covers the pure learning logic, content contracts and validation, the `validate-content` CLI and their tests. Read [/AGENT-RULES.md](../../AGENT-RULES.md) first. [architecture.md](../../spec/architecture.md) §2–§6 is authoritative for every rule summarised here.

## 1. Purity and portability
- Import Foundation only. Never import SwiftUI, SwiftData, UIKit, Combine, OSLog or any networking API. `scripts/check-core-purity.sh` enforces this.
- Never call `Date()`, `Calendar.current`, `TimeZone.current`, `Locale.current` or random generators directly. Take a `LearningClock`, `LocalCalendar` and ID generators as parameters.
- No singletons, no mutable global state, no I/O apart from the content-validation CLI reading files given as arguments.
- The package builds and its tests pass on macOS and Linux.
- Public types are value types that are `Sendable`, `Codable` and `Equatable`. Errors are typed enums with readable descriptions (`ContentError`, `SessionTransitionError`).

## 2. Contract
- Implement the internal API in architecture §3: `schedule`, `makeSession`, `nextCard`, the pure part of `submitRating` (`proposeRating` → `RatingTransition`), `calculateProgress` and `evaluateBandProgress`, plus `evaluateCalibration` and the per-session new-item allowance helpers (`newItemsIntroducedInSession`, `remainingSessionNewItemAllowance`, ADR 0021). The signatures are in [build-plan §4.5](../../spec/build-plan.md#45-learningcore-contract-surface-defined-in-m1-t03).
- Functions return proposed changes; the app commits them atomically. Nothing here persists anything.
- Missing `LearningState` means unseen. Established is always derived (`intervalDays >= 21 && successfulScheduledStreak >= 3`). `establishedAt` records the first time the condition held and is never cleared.
- IDs are opaque strings or UUIDs. Never use a displayed Spanish term as an identifier.

## 3. Scheduler v1 (`SchedulerV1.version = 1`)
- Intervals are elapsed 24-hour periods: `dueAt = ratedAt + intervalDays × 86 400 s`. They ignore DST and timezone. The interval cap is 180.
- **First rated presentation** (new or calibration):
  - Forgot on a new item → 1 day, streak 0, retry requested.
  - Forgot on a calibration card (Don't know) → 1 day, streak 0, no session retry (ADR 0017).
  - Struggled → 1 day, streak 0.
  - Knew it or Already know → 3 days, streak 1.
- **Scheduled review:**
  - Forgot → 1 day, streak 0, lapses + 1, retry requested.
  - Struggled → `max(1, floor(prev × 0.5))`, streak 0.
  - Knew it → `min(180, max(3, ceil(prev × 2)))`, streak + 1.
- **Same-session retry:** interval, due date, streak and lapses are unchanged; record the event and last rating. Forgot requests another retry if the item has had fewer than 2 retries this session; Struggled or Knew it resolves the retry.
- `alreadyKnow` is valid only in the calibration context ([ADR 0001](../../spec/decisions/0001-calibration-already-know.md)).
- Any change to scheduling behaviour needs a new scheduler version, an ADR and updated tests. Never change v1 behaviour silently. Store `schedulerVersion` on every state and event.

## 4. Queue, allowance and progression
- **Queue:**
  - Snapshot the due items (`dueAt <= now`) at session start, ordered by `dueAt` then `entryID`. Limit: 20 rated presentations, including repeats. A calibration session is the 12 sample cards and does not present retries.
  - Selection order: an eligible retry (oldest request first), then the next due item not yet rated this session, then an unseen item if allowance remains; otherwise finish. Never wait for retry eligibility. Never present the same card twice in a row. Calibration skips the retry step.
  - A retry becomes eligible after 3 other ratings since that item's last appearance. Re-check eligibility and retirement before presenting a queued item.
- **Per-session new-item limit (ADR 0021):**
  - Up to 5 distinct unseen entries introduced per practice session, counted from committed `new`-context events in that session. There is no daily cap on sessions or new items, and no adaptive recall ceiling.
  - More than 20 due at session start → no new items this session.
  - Remaining = `0` when backlogged, otherwise `max(0, 5 − distinct new items committed in this session)`. Calibration, same-session retries and unrated exposures do not count.
- **New-item selection:** within a band, by usefulness rank then `entryID`. With `activeBand > 1`, every fifth new introduction (ordinal after calibration) comes from the lowest lower band that still has unseen entries. If the chosen band is exhausted, use the lowest unlocked band. Never unlock a band because content is missing, and never select retired entries.
- **Calibration result:**
  - Band 3 if ≥ 3/4 Knew it (Already know counts) in both band 1 and band 2.
  - Otherwise band 2 if ≥ 3/4 in band 1.
  - Otherwise band 1.
  - Only first ratings count, and incomplete bands don't qualify.
- **Promotion** (one band at a time, maximum 3, no demotion). All of these must hold:
  - ≥ 30 introduced in the current band.
  - ≥ 20 current-band entries currently Established.
  - The latest 30 `scheduled` events for current-band items since the baseline have ≥ 80% Knew it.
  - Those 30 events span ≥ 7 elapsed days.

  On promotion, reset the baseline and keep all schedules.
- Define every threshold as a named constant in one place. Never weaken production thresholds for tests; advance an injected clock instead.

## 5. Content validation
Validate the following, with the same code in the app loader and in the `validate-content` CLI:
- unique IDs and all required fields present
- non-empty translations and examples
- `partOfSpeech` is `verb`, `noun` or `phrase` (ADR 0013); a `lemma` and `partOfSpeech` pair may repeat among active verb and noun entries only when each has a distinct `frontContext` (ADR 0003). Phrases are exempt from that rule but must have unique normalised text, IDs prefixed `ph-`, and must not be calibration cards. In the release profile, phrases must not exceed one third of each band's active entries
- bands 1–3, and positive ranks that are unique within each band
- 4 calibration IDs per band for bands 1–3, each existing, active and in the right band
- `entryCount` matching the file (retired entries included)
- non-empty provenance and licence
- entry `contentVersion` ≤ the manifest's, and no deleted IDs from `content/history/known-ids.json`

Profiles:
- `prototype`: at least 20 active verb and noun entries per band. Phrases are additional and do not fill this quota.
- `release`: 200 active verb and noun entries per band, every active entry `approved` in the review log, no placeholder licence, and phrases at most one third of each band's active entries.

## 6. Tests
- Use table-driven unit tests for every context and rating transition, the interval cap, exact boundary ratios (0.60 and 0.80), the daily cap, retry spacing and caps, calibration thresholds and every promotion requirement (a passing case plus one failing case per requirement).
- Write deterministic scenario tests with an injected clock and calendar: multi-day history, a missed month, repeated forgetting, no due items, an exhausted band, full content exhaustion, and DST and timezone changes.
- Name the 11 required scheduling cases from implementation §6 as listed in [build-plan §6.1](../../spec/build-plan.md#61-required-scheduling-cases-implementationmd-6), and keep them passing.
- Tests use fixed instants and explicit timezones (for example `Europe/London`, `America/New_York`). They must give the same result on every run and every machine.

## 7. Notes
Record material behaviour changes and validation evidence in [NOTES.md](NOTES.md) (create it in M1). Note any intentionally deferred behaviour, such as retries being requested but not presented in M1.
