# Agent rules
Generated from specification pack v1.0 (26 November 2026). If these rules and a specification disagree, the specification wins; fix these rules.

## 1. Sources of truth
Read in this order before changing anything:
1. [spec/product.md](spec/product.md): behaviour and scope
2. [spec/architecture.md](spec/architecture.md): components, data contracts, scheduler v1, queue and progression rules
3. [spec/implementation.md](spec/implementation.md): milestones, tests, acceptance and definition of done
4. [spec/infrastructure.md](spec/infrastructure.md): repository, CI, environments and release
5. [spec/build-plan.md](spec/build-plan.md): ordered tasks, status, resolved spec gaps and blockers
6. [spec/decisions/](spec/decisions/): ADRs that refine the specs

Then read the module rules for any area you touch:
- [ios/AGENT-RULES.md](ios/AGENT-RULES.md): app target, UI, application services, persistence, UI and integration tests
- [packages/LearningCore/AGENT-RULES.md](packages/LearningCore/AGENT-RULES.md): pure learning logic, content validation, unit and scenario tests
- [web/AGENT-RULES.md](web/AGENT-RULES.md): personal browser companion, TypeScript learning port, persistence, UI and tests

## 2. Product in one paragraph
A native, offline iPhone app (Swift, SwiftUI, SwiftData, iOS 17+) that helps an English-speaking learner build conversational Spanish for travel ([ADR 0004](spec/decisions/0004-product-focus-travel-conversation.md)). A personal web companion offers the same loop in a browser and stays in line with the Swift app ([ADR 0019](spec/decisions/0019-web-companion.md)). The central loop: see Spanish, try to recall, reveal English, rate (Forgot, Struggled, Knew it), continue. The app chooses what to practise: due reviews first, then a small, controlled number of new words. No backend. The iPhone store and the browser store do not sync.

## 3. Scope exclusions (do not implement, and do not scaffold)
Accounts, cloud sync, backend, subscriptions, advertisements, runtime AI generation, chat, grammar lessons, conjugation exercises, speech recognition, pronunciation audio, typed answers, multiple choice, reverse English-to-Spanish cards, custom decks, imports, notifications, social features and Android apps. Also no HTTP API, PostgreSQL, Descope, Docker, hosted services, analytics SDKs, third-party telemetry or live content updates. Don't create an empty backend to mirror another project. The personal web companion under `web/` is in scope and must stay in line with the Swift app. Never invent extra vocabulary when content runs out.

## 4. Settled decisions (do not reopen)
- Swift and SwiftUI, SwiftData, bundled versioned JSON content, minimum iOS 17, Swift Package Manager.
- LearningCore is a standalone Swift package with no SwiftUI or SwiftData imports, and with time, calendar and persistence injected. The web companion ports that logic to TypeScript and treats the Swift package as authoritative.
- A change to learning rules, content contracts or screen behaviour updates the Swift app and the web companion in the same change. See [web/PARITY.md](web/PARITY.md).
- Scheduler v1, queue order, retry spacing (three other ratings; at most two retries per item per session), session limit of 20 rated presentations, per-session new-item limit of 5 with unlimited sessions per day ([ADR 0021](spec/decisions/0021-unlimited-daily-practice.md)), backlog rule (more than 20 due), every-fifth foundational introduction, promotion thresholds and calibration thresholds: exactly as in architecture.md and product.md.
- Established = `intervalDays >= 21 AND successfulScheduledStreak >= 3`, always derived. Never label it "mastered".
- Content scope: the verb-and-noun core is 60 entries for the prototype and 600 (200 per band) for the MVP release. Fixed travel phrases are a third class, additional to that core and capped at one third of each band's active entries ([ADR 0003](spec/decisions/0003-content-composition-verbs-nouns.md), [ADR 0013](spec/decisions/0013-phrases-class.md), [ADR 0014](spec/decisions/0014-conjugated-chunks.md)). Verbs and nouns are chosen from a conversational Spanish frequency list with licence checks, ranked towards travel conversation ([ADR 0004](spec/decisions/0004-product-focus-travel-conversation.md)). The pinned source and selection method are in [ADR 0005](spec/decisions/0005-frequency-source-and-selection-method.md) and `content/sources/SOURCES.md`; source files are never bundled in the app. A Spanish-competent reviewer approves each entry.
- "Already know" is available on calibration cards only, before reveal, and counts as Knew it ([ADR 0001](spec/decisions/0001-calibration-already-know.md)).
- A calibration session is 12 cards and does not retry. After reveal it offers Don't know, Struggled and Knew it. Don't know is stored as Forgot ([ADR 0017](spec/decisions/0017-calibration-dont-know-no-retries.md)).
- The iPhone app remains for the owner's personal use. Don't publish the iPhone app, its builds or TestFlight without a further owner decision. [ADR 0020](spec/decisions/0020-github-pages-publication.md) allows the web companion and its vocabulary JSON to be published on GitHub Pages under CC BY-SA 4.0, with attribution on Home. The repository is public.
- Content is drafted with AI assistance and stays `pending` until a named reviewer approves it ([ADR 0002](spec/decisions/0002-content-drafting-and-review.md)).

Numeric thresholds are versioned product defaults. Changing them is a product decision; raise it with the owner instead of editing it in.

## 5. Working method
- Implement the first milestone in the [build-plan status table](spec/build-plan.md#1-status) that is not Complete. Follow its task order and dependencies.
- Each milestone must leave a demonstrable, working result. Prove the persistence and transaction path before UI polish.
- Write or update tests with the behaviour; test behaviour and boundaries, not implementation details.
- Resolve incidental engineering details with judgement. Record material decisions as short ADRs in `spec/decisions/NNNN-kebab-title.md` (context, decision, consequences). The build plan lists the expected ADRs.
- When a spec is contradictory or blocks progress, stop that part, describe the conflict precisely, and propose a resolution that stays within scope. Don't add features to work around it.
- Keep `ios/NOTES.md`, `packages/LearningCore/NOTES.md` and `web/NOTES.md` up to date with material behaviour changes and validation evidence.
- Specs, build plan and code must agree before a milestone is called Complete. Update the build-plan status table with the evidence.

## 6. Verification honesty
- Run the applicable checks (`scripts/check.sh` once it exists) and report each one as PASS, FAIL or NOT RUN with the reason.
- Never report a check as passed that didn't run. Never mark acceptance criteria complete on assumption.
- Linux runs content validation, LearningCore tests and web companion tests. It is never evidence that the iOS app builds, or that simulator or device behaviour works.
- Report missing macOS, simulator, physical device, reviewer, git remote or signing access precisely, as a blocker.
- Report a TestFlight upload separately from local build success. A TestFlight upload is not App Store readiness.

## 7. Repository hygiene
- Layout follows [infrastructure.md §1](spec/infrastructure.md) and [build-plan §4.1](spec/build-plan.md#41-target-repository-layout).
- Pin the toolchain in `scripts/toolchain.env`, and keep README and CI in step with it. No floating "latest" versions.
- Keep third-party dependencies minimal and pinned, with licences recorded in README. Prefer official or generated project tooling over hand-edited project metadata (the Xcode project is generated from `ios/project.yml`).
- Never commit secrets, certificates, API keys, provisioning profiles or real learning databases. Test fixture stores contain synthetic data only.
- Use clearly marked placeholders (`<APP_NAME>`, `<BUNDLE_ID>`, `<APPLE_TEAM_ID>`, `<REPO_OWNER>`, `<CONTENT_REVIEWER>`) until real values are supplied. Never fabricate operational values or simulator device identifiers.
- Write all user-facing text, vocabulary translations, examples and documentation in British English, avoiding US English spellings and terms.

## 8. Definition of done (implementation.md §8)
All milestone acceptance criteria are met; the applicable tests and CI pass; there is no unresolved data-loss defect; the docs reflect the delivered implementation; any scope change is explicit; outstanding release prerequisites are reported accurately. Public App Store release is a separate, later decision.
