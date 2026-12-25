import { LearningRules, SchedulerV1 } from "./constants";
import { allowanceView } from "./allowance";
import { SessionTransitionError } from "./errors";
import { schedule } from "./scheduler";
import type { LocalCalendar } from "./time";
import type {
  DailyAllowance,
  Instant,
  LearningSnapshot,
  Rating,
  RatingTransition,
  ReviewEvent,
  SessionState,
} from "./types";
import { cloneSession } from "./types";

export function proposeRating(
  session: SessionState,
  snapshot: LearningSnapshot,
  presentationID: string,
  rating: Rating,
  eventID: string,
  now: Instant,
  calendar: LocalCalendar,
): RatingTransition {
  if (session.status !== "active") throw SessionTransitionError.sessionNotActive();
  if (!session.currentPresentationID || !session.currentEntryID || !session.currentContext) {
    throw SessionTransitionError.noCurrentPresentation();
  }
  if (session.currentPresentationID !== presentationID) {
    throw SessionTransitionError.unknownPresentation(presentationID);
  }

  const context = session.currentContext;
  const entryID = session.currentEntryID;
  if (rating === "alreadyKnow") {
    if (context !== "calibration") throw SessionTransitionError.ratingNotAllowed(rating, context);
  } else if (session.revealState !== "revealed") {
    throw SessionTransitionError.answerNotRevealed();
  }
  if (!snapshot.catalog.entry(entryID)) throw SessionTransitionError.unknownEntry(entryID);

  const result = schedule(entryID, snapshot.states[entryID], rating, context, now);
  const event: ReviewEvent = {
    eventID,
    presentationID,
    sessionID: session.id,
    entryID,
    reviewedAt: now,
    localDayKey: calendar.dayKey(now),
    timezoneIdentifier: calendar.timeZoneIdentifier,
    rating,
    context,
    priorIntervalDays: result.priorIntervalDays,
    resultingIntervalDays: result.state.intervalDays,
    resultingDueAt: result.state.dueAt,
    schedulerVersion: SchedulerV1.version,
  };

  const updated = cloneSession(session);
  updated.ratedCount += 1;
  updated.lastRatedEntryID = entryID;
  delete updated.currentPresentationID;
  delete updated.currentEntryID;
  delete updated.currentContext;
  updated.revealState = "hidden";
  if (context !== "retry") updated.latestNonRetryRatingByEntry[entryID] = rating;

  if (context === "retry") {
    updated.retriesUsedByEntry[entryID] = (updated.retriesUsedByEntry[entryID] ?? 0) + 1;
    delete updated.retryEligibilityByEntry[entryID];
  }
  if (result.requestsRetry && (updated.retriesUsedByEntry[entryID] ?? 0) < LearningRules.maxRetriesPerItem) {
    updated.retryRequestCounter += 1;
    updated.retryEligibilityByEntry[entryID] = {
      requestOrder: updated.retryRequestCounter,
      eligibleAfterRatedCount: updated.ratedCount + LearningRules.retryMinimumInterveningRatings,
    };
  }

  let allowance: DailyAllowance | undefined;
  if (context === "new") {
    const view = allowanceView(snapshot, now, calendar, false);
    const stored = snapshot.allowances[view.dayKey];
    const record: DailyAllowance = stored
      ? structuredClone(stored)
      : {
          localDayKey: view.dayKey,
          timezoneIdentifier: calendar.timeZoneIdentifier,
          allowanceCeiling: view.ceiling,
          introducedEntryIDs: [],
        };
    if (!record.introducedEntryIDs.includes(entryID)) record.introducedEntryIDs.push(entryID);
    allowance = record;
  }

  return { event, state: result.state, allowance, session: updated };
}
