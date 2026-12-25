/** Scheduler v1 constants. Changing any behaviour needs a new scheduler version and an ADR. */
export const SchedulerV1 = {
  version: 1,
  secondsPerDay: 86_400,
  maxIntervalDays: 180,
  establishedMinIntervalDays: 21,
  establishedMinStreak: 3,
  firstKnewItIntervalDays: 3,
  minimumKnewItIntervalDays: 3,
} as const;

/** Queue, allowance and progression thresholds. Product defaults, versioned. */
export const LearningRules = {
  sessionPresentationLimit: 20,
  calibrationCardCount: 12,
  calibrationCardsPerBand: 4,
  calibrationSessionLimit: 12,
  backlogThreshold: 20,
  retryMinimumInterveningRatings: 3,
  maxRetriesPerItem: 2,
  baseDailyCeiling: 5,
  ceilingSampleSize: 20,
  ceilingMinimumEvents: 10,
  ceilingZeroBelowPercent: 60,
  ceilingFullFromPercent: 80,
  reducedCeiling: 2,
  foundationalEvery: 5,
  minBand: 1,
  maxBand: 3,
  promotionMinIntroduced: 30,
  promotionMinEstablished: 20,
  promotionWindow: 30,
  promotionMinKnewItPercent: 80,
  promotionMinSpanDays: 7,
  calibrationQualifyingKnewIt: 3,
} as const;
