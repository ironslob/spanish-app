# Vocabulary review checklist
For the Spanish-competent reviewer (ADR 0002). Review each entry in `content/vocabulary/entries.json`, then record the outcome in `content/review/review-log.json` (`status` of `approved` or `changesRequested`, your name in `reviewer`, an ISO date in `reviewedAt`, and any `notes`). Sign each release in `content/review/sign-off/<contentVersion>.md`.

For every entry, confirm that:
1. **Meaning.** `englishPrimary` is the right everyday meaning of this sense, in British English. Alternatives are accurate and useful, and don't blur a different sense.
2. **Display form.** Verbs are infinitives. Nouns carry the correct article (including `el agua`, `el mapa`, `el médico`).
3. **Example.** The Spanish sentence is natural, correct and not trivially inflected or obscure. The English translation matches it.
4. **Sense.** A word with several senses has one entry per sense kept, each with its own example. `frontContext` is Spanish only, appears only where needed, and doesn't give the English answer away.
5. **Regional note.** Present only where a variant matters, and labelled accurately (for example Spain versus Latin America).
6. **Travel relevance** (ADR 0004). The word would genuinely help in a travel conversation, and the ranking within the band feels right. Core verbs (for example `ser`, `estar`, `tener`, `ir`) rank highly.
7. **Band.** Bands are progression groupings, not CEFR claims. Flag any entry that is much harder or easier than its neighbours.
8. **Provenance.** Nothing is copied from a commercial deck.
9. **Phrases** (ADR 0013, ADR 0014). A phrase is a complete travel formula used as a unit, not a grammar pattern or a conjugation drill. Chunks that contain a verb form (for example "Quiero…") are still real formulae. Phrases stay within one third of each band, and none is a calibration card.

A meaning change after approval needs a new ID and the old entry retired. A wording correction that keeps the meaning keeps the ID.
