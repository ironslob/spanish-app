import { LearningRules } from "./constants";
import { allowanceView } from "./allowance";
import { SessionTransitionError } from "./errors";
import type { LocalCalendar } from "./time";
import type {
  DailyAllowance,
  IDGenerating,
  Instant,
  LearningSnapshot,
  MakeSessionResult,
  NextCardResult,
  Presentation,
  ReviewContext,
  SessionEligibility,
  SessionState,
  VocabularyEntry,
} from "./types";
import {
  cloneSession,
  instantMs,
  isBacklogged,
  newSession,
  orderedCalibrationIDs,
} from "./types";

export function dueEntryIDs(snapshot: LearningSnapshot, now: Instant): string[] {
  const nowMs = instantMs(now);
  return Object.values(snapshot.states)
    .filter((state) => instantMs(state.dueAt) <= nowMs && snapshot.catalog.isActive(state.entryID))
    .sort((a, b) => instantMs(a.dueAt) - instantMs(b.dueAt) || a.entryID.localeCompare(b.entryID))
    .map((state) => state.entryID);
}

function unseenByBand(
  snapshot: LearningSnapshot,
  excluding: Set<string>,
): Map<number, VocabularyEntry[]> {
  const active = snapshot.settings.activeBand;
  const result = new Map<number, VocabularyEntry[]>();
  for (const entry of snapshot.catalog.activeEntries) {
    if (entry.band <= active && snapshot.states[entry.id] === undefined && !excluding.has(entry.id)) {
      const list = result.get(entry.band) ?? [];
      list.push(entry);
      result.set(entry.band, list);
    }
  }
  return result;
}

export function selectNewEntry(
  snapshot: LearningSnapshot,
  excluding: Set<string>,
): VocabularyEntry | undefined {
  const unseen = unseenByBand(snapshot, excluding);
  if (unseen.size === 0) return undefined;
  const active = snapshot.settings.activeBand;
  const ordinal = 1 + snapshot.events.filter((event) => event.context === "new").length;

  if (active > LearningRules.minBand && ordinal % LearningRules.foundationalEvery === 0) {
    for (let band = LearningRules.minBand; band < active; band += 1) {
      const first = unseen.get(band)?.[0];
      if (first) return first;
    }
  }
  const inActive = unseen.get(active)?.[0];
  if (inActive) return inActive;
  for (let band = LearningRules.minBand; band <= active; band += 1) {
    const first = unseen.get(band)?.[0];
    if (first) return first;
  }
  return undefined;
}

function lockedContentRemains(snapshot: LearningSnapshot): boolean {
  return snapshot.catalog.activeEntries.some(
    (entry) => entry.band > snapshot.settings.activeBand && snapshot.states[entry.id] === undefined,
  );
}

export function evaluateEligibility(
  snapshot: LearningSnapshot,
  now: Instant,
  calendar: LocalCalendar,
): SessionEligibility {
  const due = dueEntryIDs(snapshot, now);
  const allowance = allowanceView(snapshot, now, calendar, true);
  const backlogged = due.length > LearningRules.backlogThreshold;
  const remaining = backlogged ? 0 : allowance.remaining;
  const hasCandidate = selectNewEntry(snapshot, new Set()) !== undefined;
  const newAvailable = hasCandidate ? remaining : 0;
  if (due.length > 0 || newAvailable > 0) {
    return { kind: "eligible", dueCount: due.length, newAvailable };
  }
  if (!hasCandidate) {
    return { kind: "none", reason: { kind: "allAvailableIntroduced", moreLocked: lockedContentRemains(snapshot) } };
  }
  return { kind: "none", reason: { kind: "allowanceUsedToday" } };
}

export function makeSession(
  snapshot: LearningSnapshot,
  now: Instant,
  calendar: LocalCalendar,
  ids: IDGenerating,
): MakeSessionResult {
  const eligibility = evaluateEligibility(snapshot, now, calendar);
  if (eligibility.kind === "none") return { kind: "noEligibleWork", reason: eligibility.reason };
  const due = dueEntryIDs(snapshot, now);
  const allowance = allowanceView(snapshot, now, calendar, true);
  const record: DailyAllowance = {
    localDayKey: allowance.dayKey,
    timezoneIdentifier: calendar.timeZoneIdentifier,
    allowanceCeiling: allowance.ceiling,
    introducedEntryIDs: snapshot.allowances[allowance.dayKey]?.introducedEntryIDs ?? [],
  };
  const session = newSession(
    ids.newID(),
    "practice",
    now,
    LearningRules.sessionPresentationLimit,
    due,
  );
  return { kind: "session", session, allowance: record };
}

export function makeCalibrationSession(
  catalog: LearningSnapshot["catalog"],
  now: Instant,
  ids: IDGenerating,
): SessionState | undefined {
  const cards = orderedCalibrationIDs(catalog.manifest).filter((id) => catalog.isActive(id));
  if (cards.length === 0) return undefined;
  return newSession(ids.newID(), "calibration", now, LearningRules.calibrationCardCount, cards);
}

export function nextCard(
  session: SessionState,
  snapshot: LearningSnapshot,
  now: Instant,
  calendar: LocalCalendar,
  ids: IDGenerating,
): NextCardResult {
  if (session.status !== "active") return { kind: "sessionComplete", session };

  if (session.currentPresentationID && session.currentEntryID && session.currentContext) {
    return {
      kind: "presentation",
      presentation: {
        presentationID: session.currentPresentationID,
        entryID: session.currentEntryID,
        context: session.currentContext,
        sequenceNumber: session.ratedCount + 1,
        presentationLimit: session.presentationLimit,
      },
      session,
    };
  }

  if (session.ratedCount >= session.presentationLimit) {
    return { kind: "sessionComplete", session: complete(session, now) };
  }

  if (session.kind !== "calibration") {
    const eligible = Object.entries(session.retryEligibilityByEntry)
      .filter(
        ([entryID, request]) =>
          session.ratedCount >= request.eligibleAfterRatedCount &&
          entryID !== session.lastRatedEntryID &&
          snapshot.catalog.isActive(entryID),
      )
      .sort((a, b) => a[1].requestOrder - b[1].requestOrder)[0];
    if (eligible) return present(session, eligible[0], "retry", ids);
  }

  const presented = new Set(session.entryIDsAlreadyPresented);

  if (session.kind === "calibration") {
    const next = session.pendingEntryIDs.find(
      (id) => !presented.has(id) && snapshot.catalog.isActive(id),
    );
    if (next) return present(session, next, "calibration", ids);
    return { kind: "sessionComplete", session: complete(session, now) };
  }

  const nextDue = session.pendingEntryIDs.find((id) => {
    if (presented.has(id) || !snapshot.catalog.isActive(id)) return false;
    const state = snapshot.states[id];
    return state !== undefined && instantMs(state.dueAt) <= instantMs(now);
  });
  if (nextDue) return present(session, nextDue, "scheduled", ids);

  if (!isBacklogged(session)) {
    const allowance = allowanceView(snapshot, now, calendar, false);
    if (allowance.remaining > 0) {
      const entry = selectNewEntry(snapshot, presented);
      if (entry) return present(session, entry.id, "new", ids);
    }
  }

  return { kind: "sessionComplete", session: complete(session, now) };
}

function present(
  session: SessionState,
  entryID: string,
  context: ReviewContext,
  ids: IDGenerating,
): NextCardResult {
  const updated = cloneSession(session);
  const presentationID = ids.newID();
  updated.currentPresentationID = presentationID;
  updated.currentEntryID = entryID;
  updated.currentContext = context;
  updated.revealState = "hidden";
  if (!updated.entryIDsAlreadyPresented.includes(entryID)) {
    updated.entryIDsAlreadyPresented.push(entryID);
  }
  const presentation: Presentation = {
    presentationID,
    entryID,
    context,
    sequenceNumber: session.ratedCount + 1,
    presentationLimit: session.presentationLimit,
  };
  return { kind: "presentation", presentation, session: updated };
}

function complete(session: SessionState, now: Instant): SessionState {
  const updated = cloneSession(session);
  updated.status = "completed";
  updated.completedAt = now;
  delete updated.currentPresentationID;
  delete updated.currentEntryID;
  delete updated.currentContext;
  updated.revealState = "hidden";
  return updated;
}

export function endSession(session: SessionState, now: Instant): SessionState {
  const updated = cloneSession(session);
  if (updated.status !== "active") return updated;
  updated.status = "ended";
  updated.completedAt = now;
  delete updated.currentPresentationID;
  delete updated.currentEntryID;
  delete updated.currentContext;
  updated.revealState = "hidden";
  return updated;
}

export function revealCurrentCard(session: SessionState): SessionState {
  if (session.status !== "active") throw SessionTransitionError.sessionNotActive();
  if (!session.currentPresentationID) throw SessionTransitionError.noCurrentPresentation();
  const updated = cloneSession(session);
  updated.revealState = "revealed";
  return updated;
}
