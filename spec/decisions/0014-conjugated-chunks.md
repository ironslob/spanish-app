# ADR 0014: Conversational chunks for high-frequency verb forms
Status: **Accepted** · 27 November 2026 · Accepted by the owner together with ADR 0013.

## Context
Cards show verb infinitives (`querer`, `tener`). In conversation, learners meet conjugated forms: `quiero`, `tengo`, `puedo`, `hay`. Product §3 excludes conjugation exercises, and product §7 says to avoid "trivial inflections". So the app never tests these forms directly, and they appear only inside one example sentence per word.

Two rules pull in different directions. Adding every form would break the "no conjugation exercises" rule and the "avoid trivial inflections" rule. Ignoring the forms leaves a gap that matters for speaking.

## Options considered

| Option | Within §3 and §7? | Effect on conversation |
|---|---|---|
| A. Do nothing; rely on example sentences | Yes | Forms are seen but never recalled |
| B. Add conjugated forms as separate word entries (for example `quiero` = "I want") | Conflicts with "trivial inflections" and risks looking like a conjugation drill | Direct recall of the forms |
| C. Teach common verb forms as fixed chunks, through the phrases class in ADR 0013 (for example "Quiero…", "Tengo…", "Hay…", "¿Puede…?") | Yes: a chunk is a formula, not a paradigm | Teaches the phrase a traveller actually says |
| D. Show a short conjugation panel on the card back | Conflicts with §3 | Reference only; not recall |

## Proposal
Choose **option C**. Do not add paradigm forms as word entries and do not add conjugation panels.

1. Each high-frequency verb that appears in a travel formula is taught as a chunk, with a phrase entry from ADR 0013 that contains the conjugated form, for example `ph-xxxx` "Quiero una habitación doble" (want), "Tengo una reserva" (have), "Hay un hotel cerca?" (there is).
2. A chunk must be a complete, useful formula. A chunk that exists only to show a conjugation is not allowed.
3. The validator's rule against repeated lemmas (in the word class) does not apply to phrases, so several chunks can contain the same verb.
4. The reviewer checks that each chunk is a real travel formula, not a drill.

## What this does not do
- It does not drill "tú" versus "usted" or the past tenses. Those are grammar and stay out of scope.
- It does not test the forms in isolation. A learner recognises "Quiero…" as one unit, which is the intended outcome for travel.
- It does not change scheduling.

## Consequences
- Depends on ADR 0013 being accepted. Without it, option C has no class to live in.
- Adds reviewed content: a candidate list of about 20 to 30 chunks across the travel scenarios, drafted and reviewed with the phrases.
- Product §7 "avoid trivial inflections" is kept. Product §3 "conjugation exercises" is kept.

## Decision needed
Accepted by the owner on 27 November 2026 (option C, with ADR 0013). The chunk candidates are phrases with `partOfSpeech` `phrase` in `content/vocabulary/entries.json`.