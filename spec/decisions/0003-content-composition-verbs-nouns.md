# ADR 0003: Content composition from frequent conversational verbs and nouns
Status: Accepted · 26 November 2026 · Decided by the owner

## Context
Product §7 describes the vocabulary as covering common verbs, people, food, travel, places, time, everyday objects and useful short expressions. The owner has now directed that the content is only the most common verbs and nouns used in conversational Spanish, taken from a frequency list rather than curated by topic.

This narrows the content scope. It refines product §7 for content composition; it doesn't change the counts (60 prototype, 600 release, 200 per band), the reviewer requirement (ADR 0002), or any learning rule.

## Decision
1. **Parts of speech.** Every entry is a verb or a noun (`partOfSpeech` is `verb` or `noun`). The validator rejects any other value. Adjectives, adverbs, interjections, expressions and phrases are excluded from the MVP content.
2. **Source.** The word list comes from a published frequency list of conversational or spoken Spanish. Subtitle and speech corpora are the closest fit. The chosen source, its version, its licence and its attribution are recorded in `content/sources/` before any words are imported. A source whose licence doesn't allow redistribution inside the app bundle is not used.
3. **Filtering.** From the ranked list, remove:
   - function words (articles, pronouns, prepositions, conjunctions, numerals and auxiliary-only uses)
   - proper nouns
   - inflected forms (map each to its dictionary form, and keep one entry per lemma and sense)
   - interjections and discourse markers (for example "vale" or "oye"), even though they are frequent
   - offensive or vulgar forms
   Each filtering decision is recorded with its reason in `content/sources/`.
4. **Ranking.** The usefulness rank starts from the filtered frequency order. Under [ADR 0004](0004-product-focus-travel-conversation.md) it is also weighted towards travel conversation. The reviewer may reorder it, and the reviewed order is the one that ships.
5. **Verbs.** Entries use the infinitive as the lemma. Conjugation is not taught (product §3).
6. **Senses.** A frequency list doesn't separate meanings. Each sense that is kept gets its own stable ID, its own example pair and, where needed, its own Spanish `frontContext`.
7. **Review.** ADR 0002 still applies. Frequency establishes which words are common, not what they mean or whether the examples are good.

## Consequences
- Common social expressions such as "¿Cómo estás?" or "por favor" are not entries. Learners won't get them as units from this app. This is an accepted limitation of the scope.
- The most frequent verbs (for example "hacer", "poner", "dar") have many senses, so the sense count will be higher than the entry count suggests. Sense IDs, not verb lemmas, are the unit of scheduling (architecture §1).
- The source is a proxy for conversation, not a guarantee of it. Spoken-corpus frequency is still a judgement call, and the reviewer's ranking is final for the release.
- `spec/product.md` was amended to version 1.1 to match. The chosen source and method are in [ADR 0005](0005-frequency-source-and-selection-method.md).
- The LearningCore validator enforces the part-of-speech rule and the per-lemma sense rule (see [packages/LearningCore/AGENT-RULES.md](../../packages/LearningCore/AGENT-RULES.md)).

## Amendment (27 November 2026): fixed phrases allowed
Decision 1 and the exclusion of "fixed expressions" are amended by [ADR 0013](0013-phrases-class.md): MVP content is verbs, nouns and a third class, `phrase`, for fixed travel formulae. Phrases are capped at one third of each band's active entries so that verbs and nouns remain the core. Adjectives and adverbs stay out. Conjugated verb forms are taught only as chunks inside phrases ([ADR 0014](0014-conjugated-chunks.md)), never as word entries. The "Common social expressions" limitation above is superseded for the same reason.
