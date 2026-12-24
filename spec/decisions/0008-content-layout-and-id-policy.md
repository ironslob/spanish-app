# ADR 0008: Content layout, opaque IDs and retirement
Status: Accepted · 26 November 2026 · Milestone 1 (M1-T05)

## Decision
- The app bundles `content/vocabulary/manifest.json` and `entries.json` unchanged. Development inputs (candidate pool, selection log, review log, history) stay outside the bundle.
- Entry IDs are opaque (`es-0001`), never reused and never derived from the displayed Spanish. Separate senses get separate IDs. `content/history/known-ids.json` is append-only; the validator fails if a known ID disappears. Removal is retirement (`isRetired`), which keeps history and stops the entry being selected or counted.
- `entryCount` counts every entry in the file, including retired ones. Prototype and release thresholds count active entries.
- Entry `contentVersion` is the manifest version in which the entry was added or last edited, and may not exceed the manifest's `contentVersion`.
- Every entry is a verb, a noun or a phrase (ADR 0003 as amended by ADR 0013). Nouns carry their article in `displaySpanish`; a missing article is a warning. Phrase IDs use the `ph-` prefix.
- The loader validates with the same LearningCore validator as `validate-content`. Manifest-level problems block content; invalid entries are excluded and reported. Loading never writes stored progress.
- Review state lives in `content/review/review-log.json` so the entry contract stays as specified. An approval covers a `contentVersion` and does not cover later edits.

## Consequences
- The prototype profile (≥ 20 active verb and noun entries per band) passes today. The release profile fails until there are 200 active verb and noun entries per band, phrases stay within the mix cap, and every entry is approved by a named reviewer.

## Amendment (24 December 2026)
ADR 0013 added the `phrase` class. Profile thresholds count verbs and nouns; phrases are additional and capped at one third of each band's active entries.
