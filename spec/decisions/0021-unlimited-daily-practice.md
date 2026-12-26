# ADR 0021: Unlimited daily practice, up to five new items per session
Status: Accepted · 26 December 2026 · Decided by the owner

## Context
Architecture §5 and Product §6 previously capped new introductions at 5 per local calendar day across all sessions, with an adaptive recall ceiling that could lower the daily cap to 2 (60%–79% Knew it) or 0 (below 60%). Once due reviews finished and the day's cap was reached or lowered to zero, Home showed "Today's practice is complete. Reviews will appear here when they are due.", disabled Practise, and hid Practise more on Summary.

The owner decided that there should be no limit to how much practice a learner can do in one day: if you want to practise more, you can. At the same time, keeping new introductions in small per-session batches avoids overwhelming a single sitting or creating an accidental review spike, and waiting for due reviews once every unlocked item has been introduced preserves spaced-repetition timing.

## Decision
- Remove the daily cap on practice and new items, and retire the adaptive 0/2/5 daily recall ceiling.
- Cap new introductions per practice session at `LearningRules.sessionNewItemLimit = 5` distinct unseen entries, counted from committed `new`-context events in that session. Same-session retries do not consume this per-session limit.
- Allow unlimited practice sessions in a local day. Whenever due items or unseen active entries in unlocked bands remain, Summary offers Practise more and Home keeps Practise enabled.
- Keep the 20-presentation session limit (`LearningRules.sessionPresentationLimit = 20`) and the backlog rule (`LearningRules.backlogThreshold = 20`): when more than 20 items are due at session start, that session focuses on due reviews and introduces zero new items.
- Retire `NoWorkReason.allowanceUsedToday` and Home's "Today's practice is complete" state. Practise is disabled only when nothing is due and every active entry in unlocked bands has already been introduced (`allAvailableIntroduced`), waiting until reviews are due (no early review ahead of `dueAt`).
- Keep `DailyAllowance` and `DailyAllowanceRecord` in SwiftData `SchemaV1` and the IndexedDB `allowances` store unchanged so existing stores open without a migration. Committed `new` ratings continue to log distinct `introducedEntryIDs` per local day; `allowanceCeiling` is retained for schema compatibility and is no longer enforced. Existing stored daily records with a zero ceiling or five introduced entries no longer block practice.

## Consequences
- Supersedes ADR 0011's Home state 4 ("Today's practice is complete"). The rest of ADR 0011 still stands.
- Supersedes ADR 0015's daily-ceiling rule. Elapsed 24-hour intervals across DST and timezone changes, and per-event `localDayKey` and `timezoneIdentifier` recording, remain unchanged.
- `TestHooks` replaces the `allowanceUsed` UI-test fixture with `allIntroduced` so the "no eligible work" UI test covers the remaining disabled Home state.
- Both Swift `LearningCore` / `VocabularyApp` and the TypeScript web companion are updated in the same change.
