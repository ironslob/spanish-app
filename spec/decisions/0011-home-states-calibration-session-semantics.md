# ADR 0011: Home states, copy and calibration session semantics
Status: Accepted · 26 November 2026 · Milestone 1 to 3 (UI)

## Decision
Home shows one of these states, and never uses streak, guilt, overdue or "mastered" wording:
1. **Needs onboarding:** "How much Spanish do you know?" with Beginner and Know some Spanish.
2. **Session in progress:** Resume session or End session.
3. **Ready, nothing due, new words allowed:** "Nothing due. Come back later or learn a few new words." (verbatim from product §5), Practise enabled.
4. **Nothing due, allowance used or lowered to zero:** "Today's practice is complete. Reviews will appear here when they are due." Practise disabled.
5. **No unseen entry in any unlocked band:** an accurate message that all available words have been met, with a note when harder words remain locked. Practise stays disabled until something is due.
Due, Introduced and Established counts are shown in every ready state; retired and orphaned entries are excluded.

Calibration:
- 12 cards, four per band, easier to harder, counter "n of 12". "Already know" is shown before reveal (ADR 0001).
- A calibration miss is Don't know, stored as Forgot, and does not request a same-session retry. The session completes when all 12 sample cards have a first rating ([ADR 0017](0017-calibration-dont-know-no-retries.md)). Only that first rating counts for the starting band.
- "Skip and start simple" and End session are the same action on a calibration card: the session ends, completed ratings are kept with normal schedules, the learner starts at band 1, and onboarding is not asked again. Pausing and resuming later is by leaving the app (the session persists), not by End session.
- Calibration consumes no daily allowance. Band progress is evaluated at session start, before new-item selection.
