# Web module rules
Scope: everything under `/web/`, which covers the browser companion, its TypeScript learning core, persistence, services, UI and tests. Read [/AGENT-RULES.md](../AGENT-RULES.md) first. The specs win over these rules.

## 1. Parity with the Swift app
- The iPhone app remains the primary product. The web app is a personal companion that must stay behaviourally in line with it.
- Shared source of truth for vocabulary: `content/vocabulary/manifest.json` and `entries.json`. Do not copy or fork that data into `web/`.
- Swift LearningCore remains the authoritative learning engine. `web/src/core/` is a faithful TypeScript port. A change to scheduler, queue, allowance, progression, calibration, content validation or session transitions is incomplete until the matching TypeScript files and web tests are updated in the same change.
- Screen copy, rating labels, Home states, calibration rules, Start over and save-failure behaviour must match the iOS app.
- Progress is local to the browser. Do not add sync with the iPhone store, accounts or a backend.
- Home shows the CC BY-SA attribution from `src/attribution.ts` (ADR 0020). Keep that text in step with `content/sources/SOURCES.md`.

## 2. Layers
- **UI** (`src/ui/`): view state only. No scheduling or selection logic.
- **Application services** (`src/services/`): session lifecycle, rating transactions, onboarding. They call the TypeScript core for every decision and the store for every write.
- **Persistence** (`src/persistence/`): IndexedDB records. No business rules. A store that fails to open is never deleted or recreated. Confirmed Start over clears records inside the open store.
- Inject clock, calendar and ID generators. Do not read the ambient clock inside `src/core/`.

## 3. Rating transaction
- Save each rating before advancing. Disable rating controls while a save is in flight.
- A repeated `presentationID` returns the recorded outcome and writes nothing.
- A save failure keeps the card visible with Retry save. Never silently drop a rating.
- Never auto-rate on reveal, waiting, leaving the page or ending a session.

## 4. Screens and copy
Match [ios/AGENT-RULES.md](../ios/AGENT-RULES.md) §4 and §5: British English, no streaks or "mastered", answer hidden until reveal, calibration Don't know / Already know, Start over with confirmation.

## 5. Testing
- `scripts/test-web.sh` runs the web unit tests and a production build.
- Keep the required scheduling cases, calibration rules, per-session new-item limit, unlimited daily sessions, backlog rule, duplicate-rating and Start over paths covered.
- Linux web tests are evidence for the web companion only. They are never evidence that the iOS app builds.

## 6. Notes
Record material behaviour changes and validation evidence in [NOTES.md](NOTES.md). Keep [PARITY.md](PARITY.md) in step with the Swift files it maps.
