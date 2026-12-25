# ADR 0019: Personal web companion kept in line with the Swift app
Status: Accepted · 25 December 2026 · Requested by the owner

## Context
The product is a native offline iPhone app. The owner asked for a web version that stays in line with the Swift app as development continues. The existing specs excluded web apps. Progress must remain local, and the vocabulary remains personal-use only under ADR 0005.

## Decision
- Add a personal browser companion under `web/`. It uses the same bundled vocabulary JSON, the same learning rules and the same screens and copy as the iPhone app.
- Swift LearningCore stays authoritative. The web app contains a TypeScript port of that logic, with tests that cover the required scheduling cases and the main session flows. A learning-rule or screen-behaviour change is incomplete until the web port is updated in the same change.
- Web progress lives in the browser's IndexedDB. There is no account, backend or sync with the iPhone store.
- The companion is for the owner's personal use. [ADR 0020](0020-github-pages-publication.md) allows publishing it on GitHub Pages, with CC BY-SA attribution, after the owner accepted that the site is public.
- Android apps remain out of scope.

## Consequences
- The owner can practise in a browser while the iPhone app continues to be built.
- Two learning engines must be kept aligned. `web/PARITY.md` maps the files.
- Linux can run the web tests. That is never evidence that the iOS app builds.
