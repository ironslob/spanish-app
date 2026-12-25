import { SchedulerV1 } from "./constants";
import { SessionTransitionError } from "./errors";
import type { Instant, LearningState, Rating, ReviewContext, ScheduleResult } from "./types";
import { addElapsedDays, cloneState, isEstablished } from "./types";

export function schedule(
  entryID: string,
  state: LearningState | undefined,
  rating: Rating,
  context: ReviewContext,
  now: Instant,
): ScheduleResult {
  if (rating === "alreadyKnow" && context !== "calibration") {
    throw SessionTransitionError.ratingNotAllowed(rating, context);
  }

  switch (context) {
    case "calibration":
    case "new": {
      if (state) {
        throw SessionTransitionError.invalidContext(context, `${entryID} has already been rated`);
      }
      const interval = rating === "forgot" || rating === "struggled" ? 1 : SchedulerV1.firstKnewItIntervalDays;
      const streak = rating === "knewIt" || rating === "alreadyKnow" ? 1 : 0;
      const created: LearningState = {
        entryID,
        introducedAt: now,
        lastReviewedAt: now,
        dueAt: addElapsedDays(now, interval),
        intervalDays: interval,
        lifetimeRatings: 1,
        lapseCount: 0,
        successfulScheduledStreak: streak,
        lastRating: rating,
        schedulerVersion: SchedulerV1.version,
      };
      return {
        state: created,
        priorIntervalDays: 0,
        requestsRetry: rating === "forgot" && context !== "calibration",
      };
    }
    case "scheduled": {
      if (!state) throw SessionTransitionError.missingLearningState(entryID);
      const next = cloneState(state);
      const previous = next.intervalDays;
      switch (rating) {
        case "forgot":
          next.intervalDays = 1;
          next.successfulScheduledStreak = 0;
          next.lapseCount += 1;
          break;
        case "struggled":
          next.intervalDays = Math.max(1, Math.floor(previous / 2));
          next.successfulScheduledStreak = 0;
          break;
        case "knewIt":
          next.intervalDays = Math.min(
            SchedulerV1.maxIntervalDays,
            Math.max(SchedulerV1.minimumKnewItIntervalDays, previous * 2),
          );
          next.successfulScheduledStreak += 1;
          break;
        case "alreadyKnow":
          throw SessionTransitionError.ratingNotAllowed(rating, context);
      }
      next.dueAt = addElapsedDays(now, next.intervalDays);
      next.lastReviewedAt = now;
      next.lifetimeRatings += 1;
      next.lastRating = rating;
      next.schedulerVersion = SchedulerV1.version;
      if (isEstablished(next) && next.establishedAt === undefined) next.establishedAt = now;
      return { state: next, priorIntervalDays: previous, requestsRetry: rating === "forgot" };
    }
    case "retry": {
      if (!state) throw SessionTransitionError.missingLearningState(entryID);
      const next = cloneState(state);
      const previous = next.intervalDays;
      next.lastReviewedAt = now;
      next.lifetimeRatings += 1;
      next.lastRating = rating;
      return { state: next, priorIntervalDays: previous, requestsRetry: rating === "forgot" };
    }
  }
}
