import { LearningRules } from "../core/constants";
import {
  calculateProgress,
  calibrationFirstRatings,
  evaluateBandProgress,
  evaluateCalibration,
  evaluateEligibility,
  endSession,
  isEligible,
  makeCalibrationSession,
  makeSession,
  nextCard,
  proposeRating,
  revealCurrentCard,
} from "../core";
import type {
  ContentCatalog,
  IDGenerating,
  LearnerSettings,
  LearningClock,
  LearningSnapshot,
  Presentation,
  Rating,
  ReviewEvent,
  SessionKind,
  SessionState,
  SessionEligibility,
  VocabularyEntry,
} from "../core/types";
import { isEventOrderedBefore } from "../core/types";
import type { LearningStore } from "../persistence/store";
import type { CalendarProvider } from "./clocks";

export interface HomeState {
  phase:
    | { kind: "needsOnboarding" }
    | { kind: "activeSession"; sessionKind: SessionKind }
    | { kind: "ready"; eligibility: SessionEligibility };
  introduced: number;
  established: number;
  due: number;
}

export interface CardContent {
  presentationID: string;
  entry: VocabularyEntry;
  context: Presentation["context"];
  isRevealed: boolean;
  kind: SessionKind;
  counterText: string;
}

export interface SessionSummary {
  kind: SessionKind;
  uniqueItems: number;
  newlyIntroduced: number;
  ratingCounts: Partial<Record<Rating, number>>;
  canPractiseMore: boolean;
  endedEarly: boolean;
}

export type CardStep = { kind: "card"; content: CardContent } | { kind: "finished"; summary: SessionSummary };
export type StartResult =
  | { kind: "started" }
  | { kind: "resumed" }
  | { kind: "noEligibleWork"; reason: SessionEligibility };

export class ServiceError extends Error {
  constructor(message: string) {
    super(message);
    this.name = "ServiceError";
  }
}

export class LearningService {
  constructor(
    private readonly store: LearningStore,
    private readonly catalog: ContentCatalog,
    private readonly clock: LearningClock,
    private readonly calendarProvider: CalendarProvider,
    private readonly ids: IDGenerating,
  ) {}

  async home(): Promise<HomeState> {
    const snapshot = await this.store.loadSnapshot(this.catalog);
    const active = await this.store.loadActiveSession();
    const now = this.clock.now();
    const calendar = this.calendarProvider.calendar();
    const previewed = this.promoted(snapshot).snapshot;
    const progress = calculateProgress(previewed, now, calendar);
    let phase: HomeState["phase"];
    if (active) phase = { kind: "activeSession", sessionKind: active.kind };
    else if (!snapshot.settings.onboardingComplete) phase = { kind: "needsOnboarding" };
    else phase = { kind: "ready", eligibility: progress.eligibility };
    return {
      phase,
      introduced: progress.introduced,
      established: progress.established,
      due: progress.due,
    };
  }

  async chooseBeginner(): Promise<void> {
    const settings = (await this.store.loadSnapshot(this.catalog)).settings;
    settings.onboardingComplete = true;
    settings.activeBand = LearningRules.minBand;
    settings.calibration = { status: "skipped" };
    await this.store.saveSettings(settings);
  }

  async startCalibration(): Promise<void> {
    if (await this.store.loadActiveSession()) return;
    let session = makeCalibrationSession(this.catalog, this.clock.now(), this.ids);
    if (!session) {
      await this.chooseBeginner();
      return;
    }
    session = { ...session, revealState: "hidden" };
    const settings = (await this.store.loadSnapshot(this.catalog)).settings;
    settings.calibration = { status: "inProgress", sessionID: session.id };
    await this.store.saveSession(session, undefined, settings);
  }

  async skipCalibration(): Promise<void> {
    const settings = (await this.store.loadSnapshot(this.catalog)).settings;
    const session = await this.store.loadActiveSession();
    if (session?.kind === "calibration") {
      const ended = endSession(session, this.clock.now());
      settings.onboardingComplete = true;
      settings.activeBand = LearningRules.minBand;
      settings.calibration = { status: "skipped", sessionID: session.id };
      await this.store.saveSession(ended, undefined, settings);
    }
  }

  async startOver(): Promise<void> {
    await this.store.resetAll();
  }

  async startPractice(): Promise<StartResult> {
    if (await this.store.loadActiveSession()) return { kind: "resumed" };
    const snapshot = await this.store.loadSnapshot(this.catalog);
    if (!snapshot.settings.onboardingComplete) {
      throw new ServiceError("Choose how much Spanish you know first.");
    }
    const now = this.clock.now();
    const calendar = this.calendarProvider.calendar();
    const { snapshot: working, settings: newSettings } = this.promoted(snapshot);
    const result = makeSession(working, now, calendar, this.ids);
    if (result.kind === "noEligibleWork") {
      if (newSettings) await this.store.saveSettings(newSettings);
      return { kind: "noEligibleWork", reason: { kind: "none", reason: result.reason } };
    }
    await this.store.saveSession(result.session, result.allowance, newSettings);
    return { kind: "started" };
  }

  async currentStep(): Promise<CardStep> {
    const session = await this.store.loadActiveSession();
    if (!session) throw new ServiceError("There is no active session.");
    const snapshot = await this.store.loadSnapshot(this.catalog);
    const now = this.clock.now();
    const result = nextCard(session, snapshot, now, this.calendarProvider.calendar(), this.ids);
    if (result.kind === "presentation") {
      if (JSON.stringify(result.session) !== JSON.stringify(session)) {
        await this.store.saveSession(result.session, undefined, undefined);
      }
      return { kind: "card", content: this.content(result.presentation, result.session) };
    }
    let settings: LearnerSettings | undefined;
    if (result.session.kind === "calibration") {
      settings = this.calibrationOutcome(snapshot, result.session);
    }
    await this.store.saveSession(result.session, undefined, settings);
    return { kind: "finished", summary: await this.summary(result.session) };
  }

  async reveal(presentationID: string): Promise<CardContent> {
    const session = await this.store.loadActiveSession();
    if (!session) throw new ServiceError("There is no active session.");
    if (session.currentPresentationID !== presentationID) {
      throw new ServiceError("That card is no longer the current card.");
    }
    const revealed = revealCurrentCard(session);
    if (revealed.revealState !== session.revealState) {
      await this.store.saveSession(revealed, undefined, undefined);
    }
    if (!revealed.currentEntryID || !revealed.currentContext) {
      throw new ServiceError("That card is no longer the current card.");
    }
    return this.content(
      {
        presentationID,
        entryID: revealed.currentEntryID,
        context: revealed.currentContext,
        sequenceNumber: revealed.ratedCount + 1,
        presentationLimit: revealed.presentationLimit,
      },
      revealed,
    );
  }

  async submitRating(presentationID: string, rating: Rating): Promise<"committed" | "alreadyRecorded"> {
    if (await this.store.event(presentationID)) return "alreadyRecorded";
    const session = await this.store.loadActiveSession();
    if (!session) throw new ServiceError("There is no active session.");
    const snapshot = await this.store.loadSnapshot(this.catalog);
    const transition = proposeRating(
      session,
      snapshot,
      presentationID,
      rating,
      this.ids.newID(),
      this.clock.now(),
      this.calendarProvider.calendar(),
    );
    const result = await this.store.commit(transition);
    return result.kind === "committed" ? "committed" : "alreadyRecorded";
  }

  async endActiveSession(): Promise<SessionSummary | undefined> {
    const session = await this.store.loadActiveSession();
    if (!session) return undefined;
    if (session.kind === "calibration") {
      await this.skipCalibration();
      const finished = await this.store.loadSession(session.id);
      return finished ? this.summary(finished) : undefined;
    }
    const ended = endSession(session, this.clock.now());
    await this.store.saveSession(ended, undefined, undefined);
    return this.summary(ended);
  }

  private promoted(snapshot: LearningSnapshot): { snapshot: LearningSnapshot; settings?: LearnerSettings } {
    if (!snapshot.settings.onboardingComplete) return { snapshot };
    const progress = evaluateBandProgress(snapshot);
    if (progress.kind !== "nextBand") return { snapshot };
    const working: LearningSnapshot = {
      ...snapshot,
      settings: structuredClone(snapshot.settings),
    };
    working.settings.activeBand = progress.band;
    if (progress.baselineEventID) working.settings.bandEntryBaselineEventID = progress.baselineEventID;
    else delete working.settings.bandEntryBaselineEventID;
    return { snapshot: working, settings: working.settings };
  }

  private calibrationOutcome(snapshot: LearningSnapshot, session: SessionState): LearnerSettings {
    const result = evaluateCalibration(
      calibrationFirstRatings(snapshot.events),
      this.catalog.manifest,
    );
    const settings = structuredClone(snapshot.settings);
    settings.onboardingComplete = true;
    settings.activeBand = result.startingBand;
    settings.calibration = { status: "completed", sessionID: session.id };
    const latest = [...snapshot.events].sort((a, b) => (isEventOrderedBefore(a, b) ? -1 : 1)).at(-1);
    if (latest) settings.bandEntryBaselineEventID = latest.eventID;
    return settings;
  }

  private content(presentation: Presentation, session: SessionState): CardContent {
    const entry = this.catalog.entry(presentation.entryID);
    if (!entry) throw new ServiceError(`Entry ${presentation.entryID} is not in the content.`);
    let counter: string;
    if (session.kind === "calibration") {
      const first =
        Object.keys(session.latestNonRetryRatingByEntry).length +
        (presentation.context === "calibration" ? 1 : 0);
      counter = `${Math.min(first, LearningRules.calibrationCardCount)} of ${LearningRules.calibrationCardCount}`;
    } else {
      counter = `${presentation.sequenceNumber} of up to ${presentation.presentationLimit}`;
    }
    return {
      presentationID: presentation.presentationID,
      entry,
      context: presentation.context,
      isRevealed: session.revealState === "revealed",
      kind: session.kind,
      counterText: counter,
    };
  }

  private async summary(session: SessionState): Promise<SessionSummary> {
    const events: ReviewEvent[] = await this.store.events(session.id);
    const counts: Partial<Record<Rating, number>> = {};
    for (const event of events) counts[event.rating] = (counts[event.rating] ?? 0) + 1;
    const snapshot = await this.store.loadSnapshot(this.catalog);
    const eligible =
      snapshot.settings.onboardingComplete &&
      isEligible(
        evaluateEligibility(
          this.promoted(snapshot).snapshot,
          this.clock.now(),
          this.calendarProvider.calendar(),
        ),
      );
    return {
      kind: session.kind,
      uniqueItems: new Set(events.map((event) => event.entryID)).size,
      newlyIntroduced: new Set(events.filter((event) => event.context === "new").map((event) => event.entryID))
        .size,
      ratingCounts: counts,
      canPractiseMore: eligible,
      endedEarly: session.status === "ended",
    };
  }
}
