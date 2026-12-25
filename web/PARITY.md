# Web and Swift parity map
The web companion is kept in line with the Swift app by updating the matching files in the same change. Vocabulary JSON is shared and is not duplicated.

| Swift | Web |
|---|---|
| `packages/LearningCore/Sources/LearningCore/Constants.swift` | `web/src/core/constants.ts` |
| `Time.swift` | `web/src/core/time.ts` |
| `Content.swift`, `ContentValidation.swift` | `web/src/core/types.ts`, `contentValidation.ts` |
| `State.swift`, `Session.swift` | `web/src/core/types.ts` |
| `Scheduler.swift` | `web/src/core/scheduler.ts` |
| `Allowance.swift` | `web/src/core/allowance.ts` |
| `Queue.swift` | `web/src/core/queue.ts` |
| `Transition.swift` | `web/src/core/transition.ts` |
| `Progress.swift` | `web/src/core/progress.ts` |
| `Errors.swift` | `web/src/core/errors.ts` |
| `ios/VocabularyApp/Services/LearningService.swift` | `web/src/services/learningService.ts` |
| `ios/VocabularyApp/Persistence/` | `web/src/persistence/` |
| `ios/VocabularyApp/UI/Views.swift`, `FlowModel.swift` | `web/src/ui/app.ts` |
| `content/vocabulary/*.json` | served unchanged at `/vocabulary/` |

When a product or architecture decision changes learning behaviour, update both columns and both test suites.
