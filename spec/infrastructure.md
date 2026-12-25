# Infrastructure specification
Version 1.0 · 26 November 2026

## 1. Repository
One repository:
- /spec/product.md
- /spec/architecture.md
- /spec/implementation.md
- /spec/infrastructure.md
- /spec/build-plan.md — generated before implementation
- /spec/decisions/ — material ADRs
- /ios/ — app target, app integration tests and UI tests
- /packages/LearningCore/ — pure Swift package and tests
- /web/ — personal browser companion, TypeScript learning port and tests
- /content/ — versioned vocabulary source, manifest and review/provenance records
- /scripts/ — validation and developer commands
- /.github/workflows/ — CI and release automation
- /README.md — engineer onboarding
- /AGENT-RULES.md and module rules — generated from specifications

Use separate module notes for iOS, LearningCore and the web companion. No backend directory, external database, remote environment or container stack. The web companion has no application server. It can be served locally, and it may be published as a static GitHub Pages site ([ADR 0020](decisions/0020-github-pages-publication.md)).

## 2. Development environment
A Mac with a supported stable Xcode, its selected command-line tools and an iPhone simulator is required for full application builds. Pin an exact toolchain and simulator destination when bootstrapping; record them in README and CI. Avoid floating “latest” runners/tool versions after selection.
Linux can validate content, run LearningCore tests, run the web companion tests and edit specifications, but is not evidence that the iOS app builds.
Provide documented commands for package tests, content validation, simulator build/tests and local launch. Obtain simulator identifiers from installed tooling rather than inventing device IDs.

## 3. CI
GitHub Actions runs on pull requests and the default branch.
Required checks:
1. Content/schema/provenance validation.
2. Swift formatting/lint checks using a pinned tool or documented formatter.
3. LearningCore tests.
4. Unsigned simulator build, application-service integration tests and the minimal UI smoke suite on a pinned macOS/Xcode setup.

Cache only reproducible dependency/build inputs, keyed by toolchain and lockfiles. Upload test-result bundles and failure diagnostics with short documented retention. Do not include personal learning databases.
Configure branch protection to require these checks once repository permissions permit. Local pre-commit hooks run fast formatting/content checks; CI is authoritative.

## 4. Environments and data
Development: simulator or development-signed app, fixture data.
Testing: isolated temporary stores reset per test.
Personal beta: TestFlight build with real local user data.
Production: future App Store distribution of the same architecture.

Use build configurations and bundle identifiers to isolate development from personal beta data. Never reset a real user's store to install fixtures. The learner may clear progress with Start over after confirming (ADR 0018).
Content is bundled per release. No live content update service.

## 5. Release and secrets
Version and build numbers must be explicit and increasing. Archive signed builds on macOS. Use Apple tooling for signing and distribution. Store certificates/API credentials in approved CI secrets or platform keychains, never in source.
Manual workflow dispatch for signed archives/uploads; CI on ordinary pull requests must not publish.
Repository owner, app name, bundle identifier, Apple team and signing credentials are implementation/release inputs still to be supplied. Use clearly marked placeholders in documentation, not fabricated operational values.
Missing credentials block distribution, not local development or tests.

Before beta release: tests pass, release vocabulary approved, migration validated, physical-device smoke test complete, privacy disclosures match actual behaviour.
Do not claim public App Store readiness solely from a successful TestFlight upload.

## 6. Monitoring and privacy
Use local structured diagnostic logging with no individual words/answers or personal learning history by default. No third-party telemetry in MVP. Use user-provided crash reports/platform diagnostics for beta feedback.
Document data location and the lack of app-managed sync/recovery. Standard device backups may include app data depending on settings; do not promise recovery.
No server expenditure or API keys are needed for normal use.

## 7. Handover
README must explain prerequisites, setup, exact run/test commands, repository layout, content preparation and validation, scheduling rules location, migration policy, CI, signing, release procedure and known limitations.
Record exact dependency versions and licence/provenance obligations.
New engineers should be able to run the simulator app without private service credentials.

