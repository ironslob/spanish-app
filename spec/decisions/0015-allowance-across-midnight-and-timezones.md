# ADR 0015: Allowance across midnight and timezone changes
Status: Accepted · 24 December 2026 · Milestone 2 (M2-T08)

## Context
The build plan expected an ADR for how the daily new-item allowance behaves when a session crosses midnight or the device timezone changes. The behaviour was implemented and tested, but the decision was not written down.

## Decision
- Each new-item selection uses the DailyAllowance for the local day at that moment, in the injected calendar.
- If no record exists for that day, one is created with the ceiling calculated then. Within a day the stored ceiling only falls.
- A timezone change that maps back to an existing day key reuses that record. Stored `dueAt` values do not move.
- Intervals stay elapsed 24-hour periods, including across both Europe/London DST changes.

## Consequences
The integration tests in `AllowanceAndContentTests` are the evidence: three sessions in one day, a session that crosses midnight, a timezone change that moves no `dueAt`, and London DST.
