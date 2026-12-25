# ADR 0020: Publish the web companion on GitHub Pages
Status: Accepted · 25 December 2026 · Decided by the owner after being told that a Pages site is public
Amended 25 December 2026: the owner made the repository public and enabled GitHub Pages so the site could be published.

## Context
ADR 0005 kept the app and vocabulary unpublished, so the CC BY-SA 4.0 obligations of the frequency-derived word selection did not arise. ADR 0019 added a personal web companion and repeated that ban. The owner then asked to host that companion on GitHub Pages for personal practice, and accepted that a Pages site is publicly reachable. After the first deploy failed because Pages was not enabled, the owner made the repository public and set Pages to publish from GitHub Actions.

## Decision
- Revisit ADR 0005 for this publication. The web companion and the bundled `content/vocabulary/` JSON may be published on GitHub Pages.
- The published vocabulary is shared under CC BY-SA 4.0. The web companion shows the attribution from `content/sources/SOURCES.md` on Home.
- The repository is public. `content/sources/candidate-pool.csv` and `selection-log.csv` are therefore also publicly readable. The original frequency list and lemma table are still not stored in the repository.
- The iPhone app, its builds and TestFlight stay unpublished.
- Anyone with the Pages URL can open the site. There is no Pages password on a personal GitHub account.
- Learning progress remains in each browser's IndexedDB. Publishing the site does not add accounts or sync.

## Consequences
- ADR 0005's "nothing published" position no longer covers the web companion, the vocabulary JSON it serves, or the now-public repository.
- The source frequency list and lemma table remain development inputs and are not stored in the repository.
- Entries are still `pending` review. Publication does not claim that the vocabulary has been reviewed.
- A later decision to unpublish the site, make the repository private again, or publish the iPhone app needs its own owner decision.
