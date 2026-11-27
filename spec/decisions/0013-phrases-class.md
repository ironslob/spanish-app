# ADR 0013: Fixed travel phrases as a second content class
Status: **Accepted** · 27 November 2026 · Accepted by the owner together with ADR 0014. The spec edits listed below are applied in product v1.2.

## Context
Product §7 limits MVP content to verbs and nouns and excludes "fixed expressions". Product §9 accepts that this "supports a phrasebook rather than replacing one". For conversational Spanish for travel, the most useful units are often whole formulae: "¿Cuánto cuesta?", "Una mesa para dos, por favor", "La cuenta, por favor", "No entiendo", "Perdón". A learner who knows `cuenta` and `pagar` still can't say "La cuenta, por favor" in a restaurant. This is the largest gap for conversational use.

The owner has asked for help with conversational Spanish specifically, so the gap is worth addressing. The change is a scope decision, so it is recorded here rather than made quietly.

## Proposal
1. **A second content class, `phrase`**, alongside `verb` and `noun`. Phrases are fixed formulae that a traveller would use as a unit. They are not sentences chosen at random, and they are not grammar patterns.
2. **Scope:** a phrase must be a complete, everyday formula used in travel conversation (greeting, polite request, asking for help, paying, directions, ordering, checking into accommodation, health). Grammar patterns, conjugation tables and open-ended sentence frames are excluded.
3. **Selection is by travel scenario, not frequency.** A frequency list cannot identify phrases, so the candidate list is drafted from the scenarios in product §7 and reviewed. It is not derived from the FrequencyWords source, so ADR 0005's obligations for derived lists do not apply to it. Each candidate must be original drafting or come from a source with a clear licence, recorded in `SOURCES.md`.
4. **Fields.** The same contract as a word entry (ID, display form, primary English meaning, one example pair, band, usefulness rank, provenance and licence). `lemma` is the phrase's normalised text. There is no article rule. `partOfSpeech` is `"phrase"`.
5. **Duplicates.** Phrase IDs are opaque (`ph-0001`) and never reused. Two phrases may share words (for example "¿Dónde está el baño?" and "¿Dónde está la estación?"), so duplicate detection applies to the normalised text only.
6. **Bands.** Phrases are placed in difficulty bands like words. They are not CEFR claims.
7. **Mix.** Phrases are capped at one third of each band's active entries, so that verbs and nouns still form the core. The release profile enforces this. Calibration cards stay verbs and nouns in this proposal.

## Spec edits that follow acceptance
- Product §3: the phrase class is in MVP scope and "fixed expressions" are removed from the exclusions.
- Product §7: "Every entry is a verb, a noun or a phrase, within the mix limit above"; the "Adjectives, adverbs, interjections and fixed expressions are not part of the MVP content" sentence changes to exclude adjectives and adverbs only. Interjections stay out, except as phrases.
- Product §9: the phrasebook limitation is removed or narrowed to the grammar limit.
- ADR 0003 is amended to allow phrases.
- Architecture §2 and the validator: `partOfSpeech` may be `phrase`. The validator's duplicate-lemma rule applies to normalised text.

## Consequences
- The validator needs a phrase branch and a test per new rule (mix limit, no grammar patterns, unique normalised text).
- The loader's `allowedPartsOfSpeech` set changes, which needs a test that verb-and-noun-only content still validates.
- Content work increases. Phrases need a scenario list, drafting and review, so the review pack must cover them too.
- No phrase content is bundled until the owner accepts this ADR and the reviewer has checked the scenario list.
- Scheduling does not change. Phrases follow the same scheduler, which is a known limit: a phrase is still recognised, not spoken.

## Alternatives considered
- **Leave the scope as it is.** Keeps the app focused. It leaves the main conversational gap in place.
- **Treat phrases as example sentences only.** Already partly the case, but examples are not reviewed as units and can't be scheduled on their own.
- **A separate phrasebook app.** Out of scope for a single offline app with one primary action.

## Decision
Accepted by the owner on 27 November 2026 ("Accept ADR 0013 and ADR 0014"). The spec edits above are applied, the M-plan has a phrase task (M3-T08), and the validator has phrase tests (`PhraseClassTests.swift`).

Recorded judgement calls: (1) phrases are additional to the 200 verb and noun entries per band, so each band holds 240 active entries with 40 phrases (one-sixth of the total, within the one-third cap); (2) phrase `licence` is set to CC BY-SA 4.0 to match the word entries. This is an assumption: the phrases are original drafting, and the licence field should be confirmed by the owner before any sharing (the repository is private, ADR 0005).
