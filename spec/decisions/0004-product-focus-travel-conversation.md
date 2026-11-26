# ADR 0004: Product focus on conversational Spanish for travel
Status: Accepted · 26 November 2026 · Decided by the owner

## Context
Product §1 describes the purpose as expanding Spanish vocabulary in general. Product §2 names everyday conversation and travel as the goal for the initial user. ADR 0003 limits the content to verbs and nouns from a conversational frequency list, but doesn't say which words matter most. The owner has now stated that the goal of the app is to help with conversational Spanish for travel, and that the focus should be on that.

## Decision
1. **Goal.** The app helps the learner understand and produce the Spanish used in travel conversation: getting around, staying somewhere, eating and drinking, shopping, asking for help and handling everyday exchanges while travelling.
2. **Ranking.** Among the verbs and nouns that survive the ADR 0003 filters, the usefulness rank favours words with frequent use in travel situations. Relevant areas include transport, accommodation, restaurants and ordering, shopping and prices, directions, time and schedules, money, health and emergencies, and asking for help.
3. **Core verbs stay.** High-frequency verbs and nouns that conversation needs in any setting (for example `ser`, `estar`, `tener`, `ir`, `querer`, `poder`, `decir`) remain in the content and rank highly. Travel weighting orders the content; it doesn't remove general vocabulary that travel conversation depends on.
4. **Senses.** Where a word has several senses, the travel-relevant sense is the primary one. Other senses are kept only where they're common in travel conversation, and each kept sense gets its own example pair.
5. **Examples.** Example sentences are written in travel situations where the sense allows it.
6. **Review.** The reviewer checks travel relevance as part of the checklist in `content/review/CHECKLIST.md`. The rationale for ranking decisions is recorded in the filtering log in `content/sources/` (ADR 0003). No new entry field is added.
7. **Unchanged.** Product scope exclusions, the content counts (60 prototype, 600 release, 200 per band), the learning rules, the entry schema and the reviewer requirement (ADR 0002) are all unchanged.

## Consequences
- `spec/product.md` was amended to version 1.1 (§1, §2, §7, §8, §9) to match. The selection method that implements the travel weighting is in [ADR 0005](0005-frequency-source-and-selection-method.md).
- Travel relevance is a ranking, not a stored tag. The app doesn't offer topic filtering or travel-only decks; adding either would be a scope change needing its own decision.
- The learner may find less coverage for topics outside travel, such as work or study. This is an accepted limitation of the MVP.
- Evaluation: the five-minute product check (product §8) should include whether the chosen words are useful on a trip.
