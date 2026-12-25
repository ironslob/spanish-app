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
- Learning rules, copy and session flow follow the Swift app, including calibration Don't know, 12-card quick check, daily new-word cap and Start over.
- Progress stays in the browser's IndexedDB database `vocabulary-web`. Clearing site data deletes it. There is no iPhone sync.
- A failed IndexedDB open shows an error and does not delete the database.
- The development server binds to `127.0.0.1` only.
- Start over remains available on the onboarding Home state, matching the iPhone app (ADR 0018).

## Evidence
| Date | Command | Environment | Result |
|---|---|---|---|
| 25 Dec 2026 | `scripts/test-web.sh` | Linux, Node 22.24.0 | PASS: 20 tests, production build |
| 25 Dec 2026 | `scripts/check.sh` | Linux | web tests and build PASS; core purity PASS; Swift format, LearningCore tests and content validation NOT RUN (Swift is not installed); iOS build and tests NOT RUN |
| 25 Dec 2026 | Browser pass of `scripts/run-web.sh` at `http://127.0.0.1:4173` | Chrome headless | PASS: onboarding, beginner session, reveal gating, reload persistence, Start over cancel/confirm, calibration Already know and Don't know, mobile 320 and 375 layouts |

## Not run
- Safari, a physical phone browser, and a side-by-side comparison with a running iPhone build.
- iOS simulator and device checks remain macOS work.
