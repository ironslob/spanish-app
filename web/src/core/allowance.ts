import { LearningRules } from "./constants";
import type { LearningSnapshot, ReviewEvent, SessionState } from "./types";
import { isBacklogged } from "./types";

/** Distinct new entries committed in `sessionID`. Retries and calibration events do not count (ADR 0021). */
export function newItemsIntroducedInSession(sessionID: string, events: ReviewEvent[]): number {
  const introduced = new Set<string>();
  for (const event of events) {
    if (event.sessionID === sessionID && event.context === "new") {
      introduced.add(event.entryID);
    }
  }
  return introduced.size;
}

/**
 * How many more unseen entries may be introduced in this practice session (ADR 0021).
 *
 * There is no daily cap on practice or new items; each non-backlogged session introduces up to
 * `LearningRules.sessionNewItemLimit` new entries, and unlimited sessions may be started in one day.
 */
export function remainingSessionNewItemAllowance(
  session: SessionState,
  snapshot: LearningSnapshot,
): number {
  if (isBacklogged(session)) return 0;
  const introduced = newItemsIntroducedInSession(session.id, snapshot.events);
  return Math.max(0, LearningRules.sessionNewItemLimit - introduced);
}
