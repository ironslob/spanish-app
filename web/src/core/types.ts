import { LearningRules, SchedulerV1 } from "./constants";

export type Instant = string;
export type Rating = "forgot" | "struggled" | "knewIt" | "alreadyKnow";
export type ReviewContext = "calibration" | "new" | "scheduled" | "retry";
export type SessionKind = "calibration" | "practice";
export type SessionStatus = "active" | "completed" | "ended";
export type RevealState = "hidden" | "revealed";
export type CalibrationStatus = "notStarted" | "inProgress" | "completed" | "skipped";

export const RATINGS: Rating[] = ["forgot", "struggled", "knewIt", "alreadyKnow"];

export function countsAsKnewIt(rating: Rating): boolean {
  return rating === "knewIt" || rating === "alreadyKnow";
}

export interface VocabularyEntry {
  id: string;
  lemma: string;
  displaySpanish: string;
  partOfSpeech: string;
  frontContext?: string;
  englishPrimary: string;
  englishAlternatives: string[];
  exampleSpanish: string;
  exampleEnglish: string;
  regionalNote?: string;
  band: number;
  usefulnessRank: number;
  provenance: string;
  licence: string;
  contentVersion: number;
  isRetired: boolean;
}

export interface VocabularyManifest {
  schemaVersion: number;
  contentVersion: number;
  entryCount: number;
  calibrationIDsByBand: Record<string, string[]>;
}

export const SUPPORTED_SCHEMA_VERSION = 1;

export function orderedCalibrationIDs(manifest: VocabularyManifest): string[] {
  const ids: string[] = [];
  for (let band = LearningRules.minBand; band <= LearningRules.maxBand; band += 1) {
    ids.push(...(manifest.calibrationIDsByBand[String(band)] ?? []));
  }
  return ids;
}

export class ContentCatalog {
  readonly manifest: VocabularyManifest;
  readonly entriesByID: Map<string, VocabularyEntry>;

  constructor(manifest: VocabularyManifest, entries: VocabularyEntry[]) {
    this.manifest = manifest;
    this.entriesByID = new Map(entries.map((entry) => [entry.id, entry]));
  }

  entry(id: string): VocabularyEntry | undefined {
    return this.entriesByID.get(id);
  }

  isActive(id: string): boolean {
    const entry = this.entriesByID.get(id);
    return entry !== undefined && !entry.isRetired;
  }

  get activeEntries(): VocabularyEntry[] {
    return [...this.entriesByID.values()]
      .filter((entry) => !entry.isRetired)
      .sort((a, b) => a.band - b.band || a.usefulnessRank - b.usefulnessRank || a.id.localeCompare(b.id));
  }
}

export interface LearningState {
  entryID: string;
  introducedAt: Instant;
  lastReviewedAt?: Instant;
  dueAt: Instant;
  intervalDays: number;
  lifetimeRatings: number;
  lapseCount: number;
  successfulScheduledStreak: number;
  establishedAt?: Instant;
  lastRating?: Rating;
  schedulerVersion: number;
}

export function isEstablished(state: LearningState): boolean {
  return (
    state.intervalDays >= SchedulerV1.establishedMinIntervalDays &&
    state.successfulScheduledStreak >= SchedulerV1.establishedMinStreak
  );
}

export interface ReviewEvent {
  eventID: string;
  presentationID: string;
  sessionID: string;
  entryID: string;
  reviewedAt: Instant;
  localDayKey: string;
  timezoneIdentifier: string;
  rating: Rating;
  context: ReviewContext;
  priorIntervalDays: number;
  resultingIntervalDays: number;
  resultingDueAt: Instant;
  schedulerVersion: number;
}

export function isEventOrderedBefore(lhs: ReviewEvent, rhs: ReviewEvent): boolean {
  if (lhs.reviewedAt !== rhs.reviewedAt) return lhs.reviewedAt < rhs.reviewedAt;
  return lhs.eventID.toUpperCase() < rhs.eventID.toUpperCase();
}

export interface DailyAllowance {
  localDayKey: string;
  timezoneIdentifier: string;
  allowanceCeiling: number;
  introducedEntryIDs: string[];
}

export interface CalibrationProgress {
  status: CalibrationStatus;
  sessionID?: string;
}

export interface LearnerSettings {
  onboardingComplete: boolean;
  activeBand: number;
  bandEntryBaselineEventID?: string;
  calibration: CalibrationProgress;
  schemaVersion: number;
}

export const SETTINGS_SCHEMA_VERSION = 1;

export function defaultSettings(): LearnerSettings {
  return {
    onboardingComplete: false,
    activeBand: 1,
    calibration: { status: "notStarted" },
    schemaVersion: SETTINGS_SCHEMA_VERSION,
  };
}

export interface LearningSnapshot {
  catalog: ContentCatalog;
  states: Record<string, LearningState>;
  settings: LearnerSettings;
  allowances: Record<string, DailyAllowance>;
  events: ReviewEvent[];
}

export interface RetryRequest {
  requestOrder: number;
  eligibleAfterRatedCount: number;
}

export interface SessionState {
  id: string;
  kind: SessionKind;
  startedAt: Instant;
  completedAt?: Instant;
  status: SessionStatus;
  presentationLimit: number;
  ratedCount: number;
  pendingEntryIDs: string[];
  retryEligibilityByEntry: Record<string, RetryRequest>;
  retriesUsedByEntry: Record<string, number>;
  currentPresentationID?: string;
  currentEntryID?: string;
  currentContext?: ReviewContext;
  revealState: RevealState;
  entryIDsAlreadyPresented: string[];
  latestNonRetryRatingByEntry: Record<string, Rating>;
  lastRatedEntryID?: string;
  retryRequestCounter: number;
}

export function newSession(
  id: string,
  kind: SessionKind,
  startedAt: Instant,
  presentationLimit: number,
  pendingEntryIDs: string[],
): SessionState {
  return {
    id,
    kind,
    startedAt,
    status: "active",
    presentationLimit,
    ratedCount: 0,
    pendingEntryIDs,
    retryEligibilityByEntry: {},
    retriesUsedByEntry: {},
    revealState: "hidden",
    entryIDsAlreadyPresented: [],
    latestNonRetryRatingByEntry: {},
    retryRequestCounter: 0,
  };
}

export function isBacklogged(session: SessionState): boolean {
  return session.pendingEntryIDs.length > LearningRules.backlogThreshold;
}

export interface Presentation {
  presentationID: string;
  entryID: string;
  context: ReviewContext;
  sequenceNumber: number;
  presentationLimit: number;
}

export type NextCardResult =
  | { kind: "presentation"; presentation: Presentation; session: SessionState }
  | { kind: "sessionComplete"; session: SessionState };

export type NoWorkReason =
  | { kind: "allowanceUsedToday" }
  | { kind: "allAvailableIntroduced"; moreLocked: boolean };

export type SessionEligibility =
  | { kind: "eligible"; dueCount: number; newAvailable: number }
  | { kind: "none"; reason: NoWorkReason };

export function isEligible(eligibility: SessionEligibility): boolean {
  return eligibility.kind === "eligible";
}

export type MakeSessionResult =
  | { kind: "session"; session: SessionState; allowance: DailyAllowance }
  | { kind: "noEligibleWork"; reason: NoWorkReason };

export interface RatingTransition {
  event: ReviewEvent;
  state: LearningState;
  allowance?: DailyAllowance;
  session: SessionState;
}

export interface ScheduleResult {
  state: LearningState;
  priorIntervalDays: number;
  requestsRetry: boolean;
}

export interface LearningClock {
  now(): Instant;
}

export interface IDGenerating {
  newID(): string;
}

export function instantMs(value: Instant): number {
  const ms = Date.parse(value);
  if (Number.isNaN(ms)) throw new Error(`Invalid instant ${value}`);
  return ms;
}

export function instantFromMs(ms: number): Instant {
  return new Date(ms).toISOString().replace(/\.\d{3}Z$/, "Z");
}

export function addElapsedDays(from: Instant, days: number): Instant {
  return instantFromMs(instantMs(from) + days * SchedulerV1.secondsPerDay * 1000);
}

export function cloneSession(session: SessionState): SessionState {
  return structuredClone(session);
}

export function cloneState(state: LearningState): LearningState {
  return structuredClone(state);
}
