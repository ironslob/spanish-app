import { LearningRules, SchedulerV1 } from "./constants";
import { dueEntryIDs, evaluateEligibility } from "./queue";
import type { LocalCalendar } from "./time";
import type {
  Instant,
  LearningSnapshot,
  Rating,
  SessionEligibility,
  VocabularyManifest,
} from "./types";
import { countsAsKnewIt, instantMs, isEstablished, isEventOrderedBefore } from "./types";

export interface Progress {
  introduced: number;
  established: number;
  due: number;
  eligibility: SessionEligibility;
}

export function calculateProgress(
  snapshot: LearningSnapshot,
  now: Instant,
  calendar: LocalCalendar,
): Progress {
  const counted = Object.values(snapshot.states).filter((state) => snapshot.catalog.isActive(state.entryID));
  return {
    introduced: counted.length,
    established: counted.filter(isEstablished).length,
    due: dueEntryIDs(snapshot, now).length,
    eligibility: evaluateEligibility(snapshot, now, calendar),
  };
}

export interface BandEvidence {
  currentBand: number;
  introducedInBand: number;
  establishedInBand: number;
  windowCount: number;
  windowKnewItCount: number;
  windowSpanMs: number;
  meetsAll: boolean;
}

export type BandProgressResult =
  | { kind: "unchanged"; evidence: BandEvidence }
  | { kind: "nextBand"; band: number; baselineEventID?: string };

export function bandEvidence(snapshot: LearningSnapshot): BandEvidence {
  const band = snapshot.settings.activeBand;
  const inBand = Object.values(snapshot.states).filter((state) => {
    const entry = snapshot.catalog.entry(state.entryID);
    return entry?.band === band && snapshot.catalog.isActive(state.entryID);
  });
  const ordered = [...snapshot.events].sort((a, b) =>
    isEventOrderedBefore(a, b) ? -1 : isEventOrderedBefore(b, a) ? 1 : 0,
  );
  let sinceBaseline = ordered;
  if (snapshot.settings.bandEntryBaselineEventID) {
    const index = ordered.findIndex((event) => event.eventID === snapshot.settings.bandEntryBaselineEventID);
    if (index >= 0) sinceBaseline = ordered.slice(index + 1);
  }
  const window = sinceBaseline
    .filter(
      (event) => event.context === "scheduled" && snapshot.catalog.entry(event.entryID)?.band === band,
    )
    .slice(-LearningRules.promotionWindow);
  const first = window[0];
  const last = window[window.length - 1];
  const windowSpanMs = first && last ? instantMs(last.reviewedAt) - instantMs(first.reviewedAt) : 0;
  const introducedInBand = inBand.length;
  const establishedInBand = inBand.filter(isEstablished).length;
  const windowCount = window.length;
  const windowKnewItCount = window.filter((event) => event.rating === "knewIt").length;
  const meetsAll =
    introducedInBand >= LearningRules.promotionMinIntroduced &&
    establishedInBand >= LearningRules.promotionMinEstablished &&
    windowCount >= LearningRules.promotionWindow &&
    windowKnewItCount * 100 >= LearningRules.promotionMinKnewItPercent * windowCount &&
    windowSpanMs >= LearningRules.promotionMinSpanDays * SchedulerV1.secondsPerDay * 1000;
  return {
    currentBand: band,
    introducedInBand,
    establishedInBand,
    windowCount,
    windowKnewItCount,
    windowSpanMs,
    meetsAll,
  };
}

export function evaluateBandProgress(snapshot: LearningSnapshot): BandProgressResult {
  const evidence = bandEvidence(snapshot);
  if (evidence.currentBand >= LearningRules.maxBand || !evidence.meetsAll) {
    return { kind: "unchanged", evidence };
  }
  const latest = [...snapshot.events].sort((a, b) =>
    isEventOrderedBefore(a, b) ? -1 : isEventOrderedBefore(b, a) ? 1 : 0,
  ).at(-1)?.eventID;
  return { kind: "nextBand", band: evidence.currentBand + 1, baselineEventID: latest };
}

export function calibrationFirstRatings(events: LearningSnapshot["events"]): Record<string, Rating> {
  const first: Record<string, Rating> = {};
  for (const event of [...events].sort((a, b) =>
    isEventOrderedBefore(a, b) ? -1 : isEventOrderedBefore(b, a) ? 1 : 0,
  )) {
    if (event.context === "calibration" && first[event.entryID] === undefined) {
      first[event.entryID] = event.rating;
    }
  }
  return first;
}

export interface CalibrationResult {
  startingBand: number;
  ratedPerBand: Record<number, number>;
  knewItPerBand: Record<number, number>;
}

export function evaluateCalibration(
  firstRatings: Record<string, Rating>,
  manifest: VocabularyManifest,
): CalibrationResult {
  const rated: Record<number, number> = {};
  const knew: Record<number, number> = {};
  for (let band = LearningRules.minBand; band <= LearningRules.maxBand; band += 1) {
    const cardIDs = manifest.calibrationIDsByBand[String(band)] ?? [];
    const ratings = cardIDs.map((id) => firstRatings[id]).filter((rating): rating is Rating => rating !== undefined);
    rated[band] = ratings.length;
    knew[band] = ratings.filter(countsAsKnewIt).length;
  }
  const qualifies = (band: number) =>
    (rated[band] ?? 0) >= LearningRules.calibrationCardsPerBand &&
    (knew[band] ?? 0) >= LearningRules.calibrationQualifyingKnewIt;
  const startingBand = qualifies(1) && qualifies(2) ? 3 : qualifies(1) ? 2 : 1;
  return { startingBand, ratedPerBand: rated, knewItPerBand: knew };
}
