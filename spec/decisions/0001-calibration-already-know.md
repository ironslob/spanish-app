# ADR 0001: "Already know" on calibration cards
Status: Accepted · 26 November 2026 · Decided by the owner during planning

## Context
Product §4 says calibration cards use the normal reveal and rating interaction, that "Already know" is also available during calibration only, and that it has the scheduling effect of Knew it. Product §5 says Forgot, Struggled and Knew it are available only after reveal. The specs don't say whether Already know appears before or after reveal, or whether it counts as Knew it for the starting-band thresholds ("at least 3/4 cards were Knew it").

## Decision
- Already know appears only on calibration cards, before reveal, as an alternative to Show answer. Selecting it never reveals or announces the English answer.
- It is stored as its own rating value (`alreadyKnow`) in the `calibration` context.
- It schedules exactly like Knew it on a first rated presentation: 3 days, streak 1.
- It counts as Knew it for the starting-band thresholds.
- It is never offered in practice sessions or on retry presentations. LearningCore rejects it outside the calibration context.
- After reveal, a calibration card offers Don't know, Struggled and Knew it ([ADR 0017](0017-calibration-dont-know-no-retries.md)). Don't know is stored as Forgot.

## Consequences
- The rule "rating only after reveal" still holds for the three normal ratings in every session.
- Adaptive allowance calculations are unaffected, because calibration events are excluded from them.
- Tests: scheduling equivalence with Knew it; threshold counting; rejection outside calibration; a UI check that the answer isn't in the accessibility hierarchy after choosing Already know.
