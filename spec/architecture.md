# Architecture specification
Version 1.5 · 26 December 2026
Amended from 1.4 to remove the daily new-word cap and adaptive daily ceiling: practice sessions are unlimited per day and each non-backlogged session introduces up to five new items ([ADR 0021](decisions/0021-unlimited-daily-practice.md)). Amended from 1.3 so a personal web companion ports LearningCore to TypeScript, stores progress in IndexedDB and stays in line with the Swift app ([ADR 0019](decisions/0019-web-companion.md)). Amended from 1.2 so Start over deletes every learning record after confirmation and leaves the store file in place ([ADR 0018](decisions/0018-start-over-clears-progress.md)). Amended from 1.1 so a calibration miss schedules one day and does not request a same-session retry ([ADR 0017](decisions/0017-calibration-dont-know-no-retries.md)). Amended from 1.0 so the VocabularyEntry contract and daily-ceiling wording match product v1.2 and the accepted phrase-class decisions ([ADR 0013](decisions/0013-phrases-class.md)).

## 1. Technical decisions
Use Swift and SwiftUI for a native iPhone app, with SwiftData for local persistence and bundled versioned JSON for vocabulary. Minimum deployment target: iOS 17. Use a supported stable Xcode/Swift toolchain at implementation time and pin the exact chosen versions in the repository.

Keep learning logic in a standalone Swift package with no SwiftUI or SwiftData imports. Inject time, calendar and persistence boundaries so scheduling and session selection can be tested deterministically. No network is required by any core flow.

The web companion uses the same layers. Its learning logic is a TypeScript port of LearningCore. Swift LearningCore remains authoritative: a rule change is applied there first and then ported. The web store is IndexedDB in the browser. The two stores do not sync.

Layers:
- UI: onboarding, home, card, summary; view state only.
- Application services: transactions, session lifecycle, content loading.
- LearningCore: scheduling, queue selection, daily allowances, band progression.
- Persistence: durable records and migrations.
- Bundled content: immutable vocabulary and manifest.

Do not add an HTTP API, PostgreSQL, Descope, Docker or hosted services. Those patterns apply when a backend is needed; this app does not need one.

## 2. Data contracts
All IDs are stable strings or UUIDs as appropriate; dates are absolute UTC instants. Never use a displayed Spanish term as an identifier.

VocabularyEntry:
id, lemma, displaySpanish, partOfSpeech (`verb`, `noun` or `phrase`), frontContext?, englishPrimary, englishAlternatives[], exampleSpanish, exampleEnglish, regionalNote?, band (1–3), usefulnessRank, provenance, licence, contentVersion, isRetired.

VocabularyManifest:
schemaVersion, contentVersion, entryCount, calibrationIDsByBand.

LearningState, unique by entryID:
introducedAt, lastReviewedAt?, dueAt, intervalDays, lifetimeRatings, lapseCount, successfulScheduledStreak, establishedAt?, lastRating?, schedulerVersion.
Missing state means unseen. Established is derived from intervalDays >= 21 AND successfulScheduledStreak >= 3; establishedAt is the first time this condition was reached, not permanent established status.

ReviewEvent, append-only during learning (Start over is the only deletion, ADR 0018):
eventID, presentationID (unique), sessionID, entryID, reviewedAt, localDayKey, timezoneIdentifier, rating, context (calibration/new/scheduled/retry), priorIntervalDays, resultingIntervalDays, resultingDueAt, schedulerVersion.

Session:
id, kind (calibration/practice), startedAt, completedAt?, status, presentationLimit, ratedCount, ordered pending entryIDs, retryEligibilityByEntry, currentPresentationID?, currentEntryID?, revealState, entryIDsAlreadyPresented, latestNonRetryRatingByEntry.
Persist enough state to resume the exact unanswered card and to prevent duplicate rating commits.

LearnerSettings:
onboardingComplete, activeBand, bandEntryBaselineEventID?, calibration progress, schemaVersion.
DailyAllowance (retained in SchemaV1 for backwards compatibility; no daily cap is enforced after ADR 0021):
localDayKey, timezoneIdentifier, allowanceCeiling, introducedEntryIDs.
SessionSummary can be derived from ReviewEvent plus Session.

## 3. Internal API contract
Define typed inputs/outputs before UI work:
- schedule(state?, rating, reviewContext, now) -> updatedState
- makeSession(snapshot, now, localCalendar) -> session or noEligibleWork
- nextCard(session, snapshot, now) -> presentation or sessionComplete
- submitRating(presentationID, rating, now) -> committed transition
- calculateProgress(snapshot) -> introduced, established, due
- evaluateBandProgress(snapshot) -> unchanged or nextBand

Pure LearningCore functions return proposed changes; application services commit the event, state, allowance and session changes atomically. Repeating submitRating for a committed presentation returns its recorded outcome without another event or schedule change.
Use explicit typed errors for invalid content, persistence failure and invalid session transitions.

## 4. Scheduler v1
This is a deliberately simple, versioned heuristic. All day intervals are elapsed 24-hour periods, independent of daylight saving; local calendar days are recorded on each event (`localDayKey`) and never cap practice. Compute dueAt from the actual rating time, not the previous due time. Cap intervals at 180 days.

For a first rated presentation (new or calibration):
- Forgot, and calibration Don’t know (stored as Forgot): intervalDays = 1; streak = 0; dueAt = now + 1 day.
- A new-item Forgot also requests a session retry. A calibration miss does not: the check is the 12 sample cards, and the word returns when it is due.
- Struggled: intervalDays = 1; streak = 0; dueAt = now + 1 day.
- Knew it / calibration Already know: intervalDays = 3; streak = 1; dueAt = now + 3 days.

For a scheduled review (item due when selected, not an in-session retry):
- Forgot: intervalDays = 1; streak = 0; lapseCount += 1; request retry.
- Struggled: intervalDays = max(1, floor(previousIntervalDays × 0.5)); streak = 0.
- Knew it: intervalDays = min(180, max(3, ceil(previousIntervalDays × 2))); streak += 1.
All resulting due dates use the new interval.

For a same-session retry:
- Do not increase interval, successfulScheduledStreak or lapseCount.
- Keep the prior dueAt and interval; record the event and last rating.
- Forgot requests another retry if the per-item retry limit allows it.
- Struggled or Knew it resolves the retry.
At most two retries per item per session. An unresolved item remains due on its already scheduled date.
This prevents immediate repetition from masquerading as long-term retention.

## 5. Queue and workload
Create a queue from due items (dueAt <= now), ordered by dueAt then entryID. Limit a session to 20 rated presentations.
Before each presentation:
1. Select an eligible retry, oldest request first.
2. Otherwise select the next due item not yet rated in this session.
3. Otherwise select an unseen item if new-item allowance remains.
4. Otherwise finish. Do not force waiting for retry eligibility.

A retry is eligible only after three other ratings since that item's last appearance. If the session ends before eligibility, keep its durable due schedule; no special waiting screen.
Snapshot the due queue at session start. Re-check eligibility and retirement before showing a queued item. New arrivals can wait until the next session.

Per-session new-item limit (ADR 0021):
- Limit: up to 5 distinct unseen entries introduced per practice session, counted from committed `new`-context events in that session.
- There is no daily limit on sessions or new items, and no adaptive recall ceiling that lowers the limit or blocks practice.
- If there are more than 20 due items at session start, current session new-item limit is 0 so due reviews come first.
- Remaining session new-item allowance = max(0, 5 minus distinct `new` items committed in the current session), or 0 when backlogged.
- Calibration ratings and same-session retries do not count towards the limit. Unrated exposures do not count.
- No eligible due items and no unseen active entries in unlocked bands means no session; show that all available items have been met and wait until reviews are due.
- Store `localDayKey` and `timezoneIdentifier` per event using the device calendar/timezone; schedule intervals never change on timezone changes. No anti-cheating infrastructure.

## 6. Difficulty progression and foundational coverage
activeBand starts from onboarding and can rise to band 3.
When selecting new content with activeBand > 1, reserve every fifth new introduction globally (by ordinal after calibration) for the lowest lower band that still has unseen entries. Otherwise select from activeBand. If the chosen band is exhausted, use the lowest available unlocked band. Never unlock a higher band merely because content is missing.

Promote one band when all are true:
- At least 30 introduced entries in the current band.
- At least 20 current-band entries currently satisfy Established.
- The latest 30 scheduled-review events for current-band items, since entry into this band, contain at least 80% Knew it; retries, new and calibration ratings excluded.
- Those events span at least seven elapsed days.
Reset the progression-event baseline on promotion; keep all item schedules intact. No automatic demotion in MVP; due reviews and the backlog rule take precedence over new items.
For test fixtures, advance an injected clock to exercise promotion; do not weaken production thresholds.

## 7. Durability and content updates
Save each rating transaction before advancing the card. A crash leaves either all changes committed or none. A save failure keeps the card visible with a Retry save action; it must not silently lose a rating.
On relaunch, resume the active session or allow ending it while retaining completed reviews. Only one active session.
Merge content by stable ID. Translation corrections retain progress. Material changes of meaning require a new ID and retirement of the old one. Retired entries do not enter queues; retain history. Never silently recreate a failed database. Start over, after confirmation, deletes every learning record in one transaction and keeps the store file.
Use versioned persistence migrations and fixtures. Invalid bundled content blocks affected content with a readable error; it must not corrupt stored progress.

## 8. Privacy and accessibility
Learning history remains on the device or in the browser that recorded it; no analytics SDK, remote calls, account identifiers or advertising identifiers. The iPhone store and the browser store are separate.
Support VoiceOver, Dynamic Type, light/dark appearance and Reduce Motion. Use accessible native controls and minimum 44-point targets. Meaning cannot depend only on colour.
A card flip must not expose the answer to accessibility before reveal.

