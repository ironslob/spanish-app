# Web notes
Personal browser companion for the iPhone vocabulary app. Vite, TypeScript, IndexedDB. No backend and no sync with the iPhone store.

## Layout
| Path | Role |
|---|---|
| `src/core/` | TypeScript port of LearningCore |
| `src/services/` | session lifecycle, onboarding, rating transaction |
| `src/persistence/` | IndexedDB store and in-memory test store |
| `src/ui/` | Home, onboarding, card, summary, Start over |
| `tests/` | scheduler, allowance, queue, service and IndexedDB tests |

Vocabulary is served from `content/vocabulary/` unchanged.

## Behaviour worth knowing
- Learning rules, copy and session flow follow the Swift app, including calibration Don't know, 12-card quick check, up to five new items per session with unlimited daily sessions (ADR 0021) and Start over.
- Progress stays in the browser's IndexedDB database `vocabulary-web`. Clearing site data deletes it. There is no iPhone sync.
- A failed IndexedDB open shows an error and does not delete the database.
- The development server binds to `127.0.0.1` only.
- Start over remains available on the onboarding Home state, matching the iPhone app (ADR 0018).
- Home shows the CC BY-SA attribution required by ADR 0020.
- On the card screen, "Skip and start simple" (during Quick check) and "End session" sit side by side in a colour-coded bottom footer (amber and crimson in light and dark modes).
- A GitHub Pages build uses base `/spanish-app/`. Local development still uses `/`.

## Evidence
| Date | Command | Environment | Result |
|---|---|---|---|
| 25 Dec 2026 | `scripts/test-web.sh` | Linux, Node 22.24.0 | PASS: 20 tests, production build |
| 25 Dec 2026 | `scripts/check.sh` | Linux | web tests and build PASS; core purity PASS; Swift format, LearningCore tests and content validation NOT RUN (Swift is not installed); iOS build and tests NOT RUN |
| 25 Dec 2026 | Browser pass of `scripts/run-web.sh` at `http://127.0.0.1:4173` | Chrome headless | PASS: onboarding, beginner session, reveal gating, reload persistence, Start over cancel/confirm, calibration Already know and Don't know, mobile 320 and 375 layouts |
| 25 Dec 2026 | `scripts/test-web.sh` after Pages support | Linux, Node 22.24.0 | PASS: 21 tests, local build and Pages build with base `/spanish-app/` |
| 25 Dec 2026 | Browser pass of the Pages build at `http://127.0.0.1:4180/spanish-app/` | Chrome headless | PASS: assets and vocabulary load under `/spanish-app/`, onboarding, attribution, practise and reveal |
| 26 Dec 2026 | `scripts/check.sh` after ADR 0021 (unlimited daily practice) | Linux, Node 22.23.4 | core purity PASS; web tests (25/25) and both production builds PASS; Swift format, LearningCore tests, content validation and iOS build/tests NOT RUN (Swift and macOS not installed) |
| 26 Dec 2026 | Browser pass of `scripts/run-web.sh` at `http://127.0.0.1:4173` | Chrome headless (Playwright) | PASS: Beginner onboarding, Session 1 (5 new items), Summary shows Practise more, Session 2 via Practise more (5 new distinct items), Done returns to Home with Introduced 10, Practise enabled, zero console/page errors |
| 26 Dec 2026 | Browser pass of `scripts/run-web.sh` at `http://127.0.0.1:4173` after session footer update | Chrome headless (Playwright) | PASS: Quick check and Practise card screens in light/dark modes at 1280×800, 375×667 and 320×568; side-by-side amber/crimson bottom footer (>7:1 contrast, ≥44px targets, no horizontal overflow), Skip and start simple and End session flows, zero console/page errors |

## Not run
- Safari, a physical phone browser, and a side-by-side comparison with a running iPhone build.
- iOS simulator and device checks remain macOS work.
- Live GitHub Pages deploy: Pages is enabled with GitHub Actions. The first run on `main` failed because Pages was not yet enabled. A later push to `main` is needed to publish.
