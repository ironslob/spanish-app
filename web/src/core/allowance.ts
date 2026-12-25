import { LearningRules } from "./constants";
import type { LocalCalendar } from "./time";
import type { DailyAllowance, Instant, LearningSnapshot, ReviewEvent } from "./types";
import { isEventOrderedBefore } from "./types";

export function dailyCeiling(events: ReviewEvent[]): number {
  const qualifying = events
    .filter((event) => event.context === "new" || event.context === "scheduled")
    .sort((a, b) => (isEventOrderedBefore(a, b) ? -1 : isEventOrderedBefore(b, a) ? 1 : 0))
    .slice(-LearningRules.ceilingSampleSize);
  const total = qualifying.length;
  if (total < LearningRules.ceilingMinimumEvents) return LearningRules.baseDailyCeiling;
  const knew = qualifying.filter((event) => event.rating === "knewIt").length;
  if (knew * 100 < LearningRules.ceilingZeroBelowPercent * total) return 0;
  if (knew * 100 < LearningRules.ceilingFullFromPercent * total) return LearningRules.reducedCeiling;
  return LearningRules.baseDailyCeiling;
}

export interface AllowanceView {
  dayKey: string;
  ceiling: number;
  introducedToday: number;
  remaining: number;
}

export function allowanceView(
  snapshot: LearningSnapshot,
  now: Instant,
  calendar: LocalCalendar,
  atSessionStart: boolean,
): AllowanceView {
  const dayKey = calendar.dayKey(now);
  const stored = snapshot.allowances[dayKey];
  const calculated = dailyCeiling(snapshot.events);
  let ceiling: number;
  if (stored) {
    ceiling = atSessionStart ? Math.min(stored.allowanceCeiling, calculated) : stored.allowanceCeiling;
  } else {
    ceiling = calculated;
  }
  const introducedToday = new Set(stored?.introducedEntryIDs ?? []).size;
  return {
    dayKey,
    ceiling,
    introducedToday,
    remaining: Math.max(0, ceiling - introducedToday),
  };
}

export function storedAllowance(snapshot: LearningSnapshot, dayKey: string): DailyAllowance | undefined {
  return snapshot.allowances[dayKey];
}
