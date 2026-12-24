# ADR 0016: Band evaluation timing and content-update policy
Status: Accepted · 24 December 2026 · Milestone 3 (M3-T05, M3-T07)

## Context
The build plan expected ADRs for when band progress is evaluated, how the promotion baseline is ordered, and how content updates merge. Those rules were implemented; this records them.

## Decision
- Band progress is evaluated at session start, before new-item selection, inside the session-start path. Home may preview a pending promotion so eligibility matches the next session; the promotion is persisted when a session starts or when no work remains.
- Events "since entry into this band" are those ordered after the baseline by (`reviewedAt`, `eventID`). The baseline is the last committed event at promotion, or the last calibration event at onboarding (nil for Beginner).
- Content is merged by stable ID. A correction under the same ID keeps the schedule. A meaning change needs a new ID and retirement of the old one. Retired entries leave queues and progress counts; history is kept. The validator rejects a deleted ID from `content/history/known-ids.json`.

## Consequences
Integration tests reload a second content fixture for the correction and retirement cases. The known-ID rule is covered by `ContentValidationTests.knownIDsAreNeverDeleted`.
