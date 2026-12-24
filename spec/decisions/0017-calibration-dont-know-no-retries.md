# ADR 0017: Calibration says Don't know, and ends after 12 cards
Status: Accepted · 24 December 2026 · Decided by the owner after using the quick check on a phone

## Context
Product §4 promises 12 calibration cards. Architecture §4 asked a first calibration Forgot to request a same-session retry, and ADR 0011 followed that: retries could extend the check, the counter stayed on "n of 12", and the session ended only when no retry was eligible. After reveal, the only miss rating was Forgot. On a first check that word is wrong: the learner may never have known the item. Choosing Forgot then brought the same words back, so the check kept asking after the 12 sample cards.

## Decision
- A calibration session is exactly the 12 sample cards. It ends when each has a first rating. It does not present same-session retries, including leftover retry requests from a session started on an earlier build.
- After reveal, a calibration card offers Don't know, Struggled and Knew it. Don't know is stored as `forgot` and keeps Forgot's schedule: 1 day, streak 0. It does not count as Knew it for the starting band.
- Already know stays available before reveal (ADR 0001). Practice sessions keep Forgot, Struggled and Knew it, and they still retry a Forgot.
- Words marked Don't know stay due on that one-day schedule. The next practice session can review them.

## Consequences
- The onboarding copy "12 quick cards" matches the session length, including when every card is unknown.
- Starting-band thresholds are unchanged: only Knew it and Already know count.
- ADR 0011's calibration retry rule is replaced by this decision. The rest of ADR 0011 still stands.
- Tests: a calibration miss schedules one day and requests no retry; an all-unknown check records 12 calibration events and completes; an older session with a pending retry continues with the remaining sample cards only.
