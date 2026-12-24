# ADR 0018: Start over clears stored progress
Status: Accepted · 24 December 2026 · Requested by the owner to restart testing from a first launch

## Context
Progress lives only in the on-device SwiftData store. Reinstalling the app, or deleting that file by hand, was the only way to return to the starting questions. The owner asked for a way to clear the stored data and start over while testing. Fixture hooks still refuse a real store (ADR 0010), and a store that fails to open is still never deleted automatically (ADR 0009).

## Decision
- Home offers Start over on every loaded Home state, including onboarding and an unfinished session.
- The action asks for confirmation. Confirming deletes every learning record in one transaction: learning states, review events, sessions, daily allowances and learner settings. The store file stays in place.
- After a successful clear, Home asks "How much Spanish do you know?" again. A failed clear leaves the existing records and shows a retry message.
- Review events stay append-only during ordinary learning. Start over is the only path that deletes them.
- The control is available in Debug and Release, so a development-signed phone build and a later personal beta can both restart.

## Consequences
- Testing a first launch no longer requires deleting the app.
- Cancelling the confirmation keeps progress unchanged.
- Integration tests cover the cleared snapshot, relaunch, and a fresh Beginner start. A UI smoke test covers cancel and confirm.
