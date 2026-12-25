import { ContentCatalog, type LearningSnapshot, type Rating, type ReviewEvent, type VocabularyEntry } from "../src/core/types";
import { LocalCalendar } from "../src/core/time";
import { SequentialIDs } from "../src/services/clocks";
import { makeSession, nextCard, proposeRating, revealCurrentCard } from "../src/core";

export const utc = new LocalCalendar("UTC");
export const london = new LocalCalendar("Europe/London");
export const t0 = "2027-01-04T09:00:00Z";
export const dayMs = 86_400_000;

export function addMs(instant: string, ms: number): string {
  return new Date(Date.parse(instant) + ms).toISOString().replace(/\.\d{3}Z$/, "Z");
}

export function makeEntry(id: string, band: number, rank: number, pos = "verb"): VocabularyEntry {
  return {
    id,
    lemma: `lemma-${id}`,
    displaySpanish: pos === "noun" ? `el lemma-${id}` : `lemma-${id}`,
    partOfSpeech: pos,
    englishPrimary: `meaning of ${id}`,
    englishAlternatives: [],
    exampleSpanish: `Ejemplo ${id}.`,
    exampleEnglish: `Example ${id}.`,
    band,
    usefulnessRank: rank,
    provenance: "test",
    licence: "CC BY-SA 4.0",
    contentVersion: 1,
    isRetired: false,
  };
}

export function makeCatalog(perBand = 20): ContentCatalog {
  const entries: VocabularyEntry[] = [];
  const calibration: Record<string, string[]> = {};
  for (let band = 1; band <= 3; band += 1) {
    for (let index = 1; index <= perBand; index += 1) {
      const id = `e${band}-${String(index).padStart(2, "0")}`;
      entries.push(makeEntry(id, band, index));
      if (index <= 4) calibration[String(band)] = [...(calibration[String(band)] ?? []), id];
    }
  }
  return new ContentCatalog(
    { schemaVersion: 1, contentVersion: 1, entryCount: entries.length, calibrationIDsByBand: calibration },
    entries,
  );
}

export function makeState(
  id: string,
  options: {
    interval?: number;
    streak?: number;
    due: string;
    lapses?: number;
    introducedAt?: string;
    establishedAt?: string;
  },
) {
  return {
    entryID: id,
    introducedAt: options.introducedAt ?? t0,
    lastReviewedAt: options.introducedAt ?? t0,
    dueAt: options.due,
    intervalDays: options.interval ?? 3,
    lifetimeRatings: 1,
    lapseCount: options.lapses ?? 0,
    successfulScheduledStreak: options.streak ?? 1,
    establishedAt: options.establishedAt,
    lastRating: "knewIt" as const,
    schedulerVersion: 1,
  };
}

export function makeEvent(
  id: number,
  at: string,
  rating: Rating,
  context: ReviewEvent["context"],
  entry = "e1-01",
): ReviewEvent {
  return {
    eventID: `10000000-0000-0000-0000-${String(id).padStart(12, "0")}`,
    presentationID: `20000000-0000-0000-0000-${String(id).padStart(12, "0")}`,
    sessionID: "30000000-0000-0000-0000-000000000001",
    entryID: entry,
    reviewedAt: at,
    localDayKey: utc.dayKey(at),
    timezoneIdentifier: "UTC",
    rating,
    context,
    priorIntervalDays: 0,
    resultingIntervalDays: 1,
    resultingDueAt: addMs(at, dayMs),
    schedulerVersion: 1,
  };
}

export class Sim {
  snapshot: LearningSnapshot;
  calendar: LocalCalendar;
  ids = new SequentialIDs();
  session: ReturnType<typeof makeSession> extends infer _T ? import("../src/core/types").SessionState | undefined : never;

  constructor(catalog = makeCatalog(), calendar = utc, activeBand = 1) {
    this.snapshot = {
      catalog,
      states: {},
      settings: {
        onboardingComplete: true,
        activeBand,
        calibration: { status: "skipped" },
        schemaVersion: 1,
      },
      allowances: {},
      events: [],
    };
    this.calendar = calendar;
  }

  start(now: string): boolean {
    const result = makeSession(this.snapshot, now, this.calendar, this.ids);
    if (result.kind === "noEligibleWork") {
      this.session = undefined;
      return false;
    }
    this.snapshot.allowances[result.allowance.localDayKey] = result.allowance;
    this.session = result.session;
    return true;
  }

  rateNext(now: string, rating: Rating): ReviewEvent | undefined {
    if (!this.session) return undefined;
    const next = nextCard(this.session, this.snapshot, now, this.calendar, this.ids);
    if (next.kind === "sessionComplete") {
      this.session = next.session;
      return undefined;
    }
    let working = next.session;
    if (rating !== "alreadyKnow") working = revealCurrentCard(working);
    const transition = proposeRating(
      working,
      this.snapshot,
      next.presentation.presentationID,
      rating,
      this.ids.newID(),
      now,
      this.calendar,
    );
    this.snapshot.events.push(transition.event);
    this.snapshot.states[transition.event.entryID] = transition.state;
    if (transition.allowance) this.snapshot.allowances[transition.allowance.localDayKey] = transition.allowance;
    this.session = transition.session;
    return transition.event;
  }

  runSession(start: string, rating: Rating = "knewIt"): ReviewEvent[] {
    if (!this.start(start)) return [];
    const events: ReviewEvent[] = [];
    let now = start;
    for (;;) {
      const event = this.rateNext(now, rating);
      if (!event) break;
      events.push(event);
      now = addMs(now, 10_000);
    }
    return events;
  }
}
