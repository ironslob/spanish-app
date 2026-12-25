# ADR 0020: Publish the web companion on GitHub Pages
Status: Accepted · 25 December 2026 · Decided by the owner after being told that a Pages site is public

## Context
ADR 0005 kept the app and vocabulary unpublished, so the CC BY-SA 4.0 obligations of the frequency-derived word selection did not arise. ADR 0019 added a personal web companion and repeated that ban. The owner then asked to host that companion on GitHub Pages for personal practice, and accepted that a Pages site is publicly reachable even while the repository stays private.

## Decision
- Revisit ADR 0005 for this publication only. The web companion and the bundled `content/vocabulary/` JSON may be published on GitHub Pages.
- The published vocabulary is shared under CC BY-SA 4.0. The web companion shows the attribution from `content/sources/SOURCES.md` on Home.
- The repository stays private. The iPhone app, its builds, TestFlight and the development source lists stay unpublished.
- Anyone with the Pages URL can open the site. There is no Pages password on a personal GitHub account.
- Learning progress remains in each browser's IndexedDB. Publishing the site does not add accounts or sync.

## Consequences
- ADR 0005's "nothing published" position no longer covers the web companion or the vocabulary JSON it serves.
- The source frequency list, lemma table and candidate pool remain development inputs and are not published.
- Entries are still `pending` review. Publication does not claim that the vocabulary has been reviewed.
- A later decision to unpublish the site, or to publish the iPhone app, needs its own owner decision.
