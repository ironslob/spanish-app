# Content provenance
Version 1 of the vocabulary was prepared on 26 November 2026 (60 prototype entries) and expanded on 27 November 2026 to 720 entries: 600 verbs and nouns plus 120 fixed travel phrases (ADR 0013, ADR 0014).

- **Selection:** words were chosen using the pinned frequency list and lemma table in [sources/SOURCES.md](sources/SOURCES.md), following [ADR 0005](../spec/decisions/0005-frequency-source-and-selection-method.md). Per-entry reasons and source ranks are in [sources/selection-log.csv](sources/selection-log.csv).
- **Drafting:** lemmas, display forms, translations, example sentences and regional notes were drafted with AI assistance ([ADR 0002](../spec/decisions/0002-content-drafting-and-review.md)). Phrases were drafted from the travel scenarios in product §7, not from the frequency list. They are original text, not copied from any commercial deck, textbook or dictionary.
- **Review status:** every entry is `pending` in [review/review-log.json](review/review-log.json). AI assistance does not replace review. A Spanish-competent reviewer must approve entries before any release claim (`validate-content --profile release`).
- **Licence:** entries carry `CC BY-SA 4.0` because the word selection derives from a CC BY-SA 4.0 list. [ADR 0020](../spec/decisions/0020-github-pages-publication.md) allows the web companion and this vocabulary JSON to be published on GitHub Pages, with attribution on Home.
- **Not bundled:** the source frequency list, the lemma table and the candidate pool are development inputs only.
