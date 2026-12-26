# Implementation specification
Version 1.0 · 26 November 2026

## 1. Working approach
/spec is the source of truth. Use incremental milestones that each leave a demonstrable, working result. Resolve incidental engineering details with judgement; record material decisions as short ADRs under /spec/decisions. Do not expand product scope.

Before implementation, generate /spec/build-plan.md with goal, tasks, dependencies, acceptance criteria, verification and risks for each milestone.
The implementation agent generates /AGENT-RULES.md, /ios/AGENT-RULES.md, /packages/LearningCore/AGENT-RULES.md and /web/AGENT-RULES.md from this pack. Root rules route readers to all four specs and relevant module rules. Also generate a short /AGENTS.md that points compatible agents to /AGENT-RULES.md. Do not create an empty backend just to mirror another project. The web companion under /web is in scope ([ADR 0019](decisions/0019-web-companion.md)) and must stay in line with the Swift app.

## 2. Milestone 1 — Complete offline flashcard loop
Goal: prove that the core interaction is pleasant and durable.
Tasks:
- Create native app, local data store and standalone LearningCore package.
- Define internal contracts, fixtures and initial integration tests before wiring screens.
- Bundle 60 reviewed verb and noun entries and validate their schema. Phrases, when present, are additional ([ADR 0013](decisions/0013-phrases-class.md)).
- Implement home, reveal, three ratings, summary and transaction-safe persistence.
- Persist unanswered-card state and completed ratings across termination.
Acceptance:
- A user can complete a session offline and relaunch without lost progress.
- Answer cannot be rated or read by VoiceOver before reveal.
- Repeated taps commit exactly one review.
- Persistence failure is visible and recoverable.
Dependencies: macOS/Xcode for app execution, starter vocabulary.
Risks: UI polish masking persistence defects; prove the transaction path first.

## 3. Milestone 2 — Adaptive review and controlled new words
Goal: make next-card selection useful across repeated days.
Tasks:
- Implement scheduler v1 exactly as architecture.md specifies.
- Add due ordering, retry spacing/caps, daily allowances and backlog restriction.
- Derive accurate Introduced, Established and due counters.
Acceptance:
- First Knew it schedules three days; next scheduled Knew it schedules six.
- Forgot on an established item resets interval to one day and established status becomes false.
- Same-session retry success never increases long-term interval.
- With 21 due items, session introduces zero new entries.
- Multiple sessions cannot exceed the daily new-item allowance.
- Sessions end at 20 ratings or exhaustion; overdue work carries forward.
Dependencies: milestone 1.
Risks: over-expansion from retry success; duplicate records; midnight boundaries.

## 4. Milestone 3 — Starting level and vocabulary progression
Goal: start appropriately and increase difficulty without abandoning foundations.
Tasks:
- Implement beginner/calibration paths, resumable onboarding and skip behaviour.
- Implement band advancement and every-fifth foundational new item.
- Expand reviewed content to 600 verb and noun entries (200 per band) plus fixed travel phrases within the mix cap, with manifest and provenance ([ADR 0013](decisions/0013-phrases-class.md), [ADR 0014](decisions/0014-conjugated-chunks.md)).
Acceptance:
- Unsampled vocabulary is never automatically marked known.
- Calibration can start at bands 1, 2 or 3 according to the exact thresholds.
- Promotion fails if any evidence requirement is missing.
- Promoted users continue to receive due reviews from lower bands.
- Exhausted content has a graceful state; no generation or network dependency.
Dependencies: milestones 1–2; content review.
Risks: content quality and false confidence from a short calibration. Explain limitations without adding a larger assessment.

## 5. Milestone 4 — Reliable personal TestFlight release
Goal: deliver a small, usable app.
Tasks:
- Complete accessibility, app lifecycle and migration checks.
- Set up CI, signing workflow, release documentation and privacy disclosures.
- Test on a physical iPhone and distribute a signed TestFlight build when credentials are supplied.
Acceptance:
- Aeroplane-mode cold launch and complete session succeed on a real device.
- Relaunch, interrupted save, timezone/DST changes and previous-version migration are covered.
- A fresh engineer can run and test the app from README instructions.
- Release vocabulary has explicit review sign-off.
- Report TestFlight upload separately from local build success.
Dependencies: milestones 1–3; Apple developer access.
Risks: signing/account setup and unreviewed vocabulary are release blockers, not reasons to expand architecture.

## 6. Test strategy
Use tests for behaviour and boundaries, not implementation mirroring.
- LearningCore unit tests: table-driven rating transitions, exact boundary ratios (0.60/0.80), daily cap, promotion thresholds, interval cap and same-session retry treatment.
- Deterministic scenario tests: multi-day learner history, missed month, repeated forgetting, no due items, exhausted band, full content exhaustion.
- Integration tests through application services and real temporary persistence: rating transaction, duplicate submission, crash/relaunch state, migration and content merge.
- UI tests: onboarding to completed session; reveal/rate gating; resume; no eligible work.
- Content validation: unique IDs, required fields, nonempty translations/examples, valid bands/ranks, complete calibration IDs, correct manifest count and provenance.
- Manual checks: physical-device offline behaviour, VoiceOver answer hiding, largest Dynamic Type, Reduce Motion.

Required scheduling cases:
1. Unseen + Knew it at T => due T + 3 days.
2. Scheduled interval 3 + Knew it at T => interval 6.
3. Scheduled interval 21 + Struggled => interval 10, streak 0.
4. Scheduled interval 21 + Forgot => interval 1, streak 0, one lapse.
5. Retry after Forgot + Knew it => unchanged one-day schedule.
6. 19/20 and 20/20 presentations never produce a 21st rating.
7. Retry with only two intervening ratings stays ineligible; three makes it eligible.
8. Nine historical qualifying ratings keep default ceiling; ten at 50% sets zero.
9. New local day resets allowance; DST does not alter elapsed due intervals.
10. Failed/repeated commit never consumes allowance twice.
11. A correction with the same content ID preserves schedule; a retired item stops appearing.

## 7. Engineering conventions
Typed Swift APIs, small modules, explicit errors and injected dependencies. Avoid mutable global clocks or singletons in LearningCore. Use Swift Package Manager; use official project tooling rather than hand-writing fragile project metadata when tooling can generate it.
Keep third-party dependencies minimal; choose supported stable releases at implementation time, pin them and record licences.
No secrets or user learning databases in git. No fake “passed” checks: document missing macOS, device or signing access precisely.
Maintain concise per-module implementation notes recording material behaviour changes and validation. Specs and code must agree before declaring a milestone complete.

## 8. Definition of done
All milestone acceptance criteria met; applicable tests and CI pass; no unresolved data-loss defect; docs reflect the delivered implementation; changed scope is explicit; outstanding release prerequisites are reported accurately. A Swift learning-rule or screen-behaviour change also updates the web companion in the same change. Public App Store release is a separate later decision.

