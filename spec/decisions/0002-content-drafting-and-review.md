# ADR 0002: Vocabulary drafting and review
Status: Accepted · 26 November 2026 · Decided by the owner during planning

## Context
Product §7 requires 60 reviewed entries for the prototype and 600 for the MVP release, approved by a Spanish-competent reviewer. AI assistance may help preparation but doesn't replace review, and commercial decks must not be copied without rights. The initial user (A1–A2) is not the intended reviewer. No reviewer is named yet.

## Decision
- The implementation agent drafts original entries with AI assistance, following the content rules in product §7 and architecture §2: stable sense IDs, the article on nouns, a Spanish-only front context where needed, British English translations, and regional notes only where necessary.
- Every drafted entry starts as `pending` in `content/review/review-log.json`. `PROVENANCE.md` discloses AI-assisted drafting and the absence of copied commercial material.
- A named Spanish-competent reviewer (`<CONTENT_REVIEWER>`, to be supplied) approves, or requests changes to, each entry using `content/review/CHECKLIST.md`. They sign each release in `content/review/sign-off/<contentVersion>.md`.
- Each entry's `licence` field is `CC BY-SA 4.0` ([ADR 0005](0005-frequency-source-and-selection-method.md)). The release validation profile rejects empty or placeholder licences and unapproved entries.

## Consequences
- Engineering work is not blocked by review. The "reviewed" parts of the M1 and M3 acceptance criteria and the M4 release sign-off stay Blocked until the reviewer approves, and are reported as such.
- Review changes that alter a meaning create a new ID and retire the old one. Corrections that keep the meaning keep the ID (architecture §7).
