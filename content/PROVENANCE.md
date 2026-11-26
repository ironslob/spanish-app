# Content provenance
Version 1 of the vocabulary (60 entries) was prepared on 26 November 2026.

- **Selection:** words were chosen using the pinned frequency list and lemma table in [sources/SOURCES.md](sources/SOURCES.md), following [ADR 0005](../spec/decisions/0005-frequency-source-and-selection-method.md). Per-entry reasons and source ranks are in [sources/selection-log.csv](sources/selection-log.csv).
- **Drafting:** lemmas, display forms, translations, example sentences and regional notes were drafted with AI assistance ([ADR 0002](../spec/decisions/0002-content-drafting-and-review.md)). They are original text, not copied from any commercial deck, textbook or dictionary.
- **Review status:** every entry is `pending` in [review/review-log.json](review/review-log.json). AI assistance does not replace review. A Spanish-competent reviewer must approve entries before any release claim (`validate-content --profile release`).
- **Licence:** entries carry `CC BY-SA 4.0` because the word selection derives from a CC BY-SA 4.0 list. The project is for personal use only and is not shared ([ADR 0005](../spec/decisions/0005-frequency-source-and-selection-method.md)).
- **Not bundled:** the source frequency list, the lemma table and the candidate pool are development inputs only.
