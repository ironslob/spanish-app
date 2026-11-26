# ADR 0007: Scheduler v1 and session logic delivered as one LearningCore unit; field semantics
Status: Accepted · 26 November 2026 · Milestone 1 (M1-T04, M1-T06)

## Context
Build plan §3.1 item 1 planned to split scheduler v1 across M1 (first-rated and scheduled contexts, base cap) and M2 (retries, 180-day cap, adaptive ceilings, backlog, counters). The first full build implemented LearningCore in one pass, because the pieces share data structures (`SessionState`, `DailyAllowance`) and splitting them would have meant throwaway code.

## Decision
- LearningCore implements all of scheduler v1 (`schedulerVersion = 1`), the queue, retries, adaptive daily ceiling, backlog rule, every-fifth foundational introduction, band progression and calibration in one pure module, with tests. This is the logic of M1 through M3; the app (UI, persistence, onboarding) was built on top of it in the same pass.
- Milestone status is judged by acceptance evidence, not by when code landed (see the status table).
- Field semantics: `lifetimeRatings` counts every committed rating (including retries and calibration); `lastReviewedAt` and `lastRating` update on every committed rating; retry presentations change no interval, due date, streak or lapse count; `establishedAt` is set the first time interval ≥ 21 days and streak ≥ 3, and is never cleared; Established is always derived.
- `dueAt = ratedAt + intervalDays × 86,400 s` (elapsed time, DST ignored).
- Integer percentage arithmetic is used at the 0.60 and 0.80 ceiling boundaries and the 0.80 promotion boundary.

## Consequences
- M2 and M3 logic is implemented and unit-tested, but their milestone acceptance still depends on the items listed in the build-plan status table (for example 600 reviewed entries).
- Changing any behaviour above needs a new scheduler version and an ADR.
