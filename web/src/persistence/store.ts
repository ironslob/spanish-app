import type {
  ContentCatalog,
  DailyAllowance,
  LearnerSettings,
  LearningSnapshot,
  LearningState,
  RatingTransition,
  ReviewEvent,
  SessionState,
} from "../core/types";
import { defaultSettings, isEventOrderedBefore } from "../core/types";

export class PersistenceError extends Error {
  constructor(message: string) {
    super(message);
    this.name = "PersistenceError";
  }
}

export type CommitResult = { kind: "committed" } | { kind: "alreadyCommitted"; event: ReviewEvent };

export interface LearningStore {
  loadSnapshot(catalog: ContentCatalog): Promise<LearningSnapshot>;
  loadActiveSession(): Promise<SessionState | undefined>;
  loadSession(id: string): Promise<SessionState | undefined>;
  event(forPresentationID: string): Promise<ReviewEvent | undefined>;
  events(forSessionID: string): Promise<ReviewEvent[]>;
  saveSession(
    session: SessionState,
    allowance: DailyAllowance | undefined,
    settings: LearnerSettings | undefined,
  ): Promise<void>;
  saveSettings(settings: LearnerSettings): Promise<void>;
  commit(transition: RatingTransition): Promise<CommitResult>;
  resetAll(): Promise<void>;
}

export class MemoryLearningStore implements LearningStore {
  private states = new Map<string, LearningState>();
  private eventsByID = new Map<string, ReviewEvent>();
  private eventsByPresentation = new Map<string, ReviewEvent>();
  private sessions = new Map<string, SessionState>();
  private allowances = new Map<string, DailyAllowance>();
  private settings: LearnerSettings | undefined;
  failNextSave = false;

  async loadSnapshot(catalog: ContentCatalog): Promise<LearningSnapshot> {
    const allowances: Record<string, DailyAllowance> = {};
    for (const [key, value] of this.allowances) allowances[key] = structuredClone(value);
    const states: Record<string, LearningState> = {};
    for (const [key, value] of this.states) states[key] = structuredClone(value);
    return {
      catalog,
      states,
      settings: structuredClone(this.settings ?? defaultSettings()),
      allowances,
      events: [...this.eventsByID.values()].map((event) => structuredClone(event)),
    };
  }

  async loadActiveSession(): Promise<SessionState | undefined> {
    const active = [...this.sessions.values()].filter((session) => session.status === "active");
    if (active.length > 1) throw new PersistenceError("Another session is already active.");
    return active[0] ? structuredClone(active[0]) : undefined;
  }

  async loadSession(id: string): Promise<SessionState | undefined> {
    const session = this.sessions.get(id);
    return session ? structuredClone(session) : undefined;
  }

  async event(forPresentationID: string): Promise<ReviewEvent | undefined> {
    const event = this.eventsByPresentation.get(forPresentationID);
    return event ? structuredClone(event) : undefined;
  }

  async events(forSessionID: string): Promise<ReviewEvent[]> {
    return [...this.eventsByID.values()]
      .filter((event) => event.sessionID === forSessionID)
      .map((event) => structuredClone(event))
      .sort((a, b) => (isEventOrderedBefore(a, b) ? -1 : 1));
  }

  async saveSession(
    session: SessionState,
    allowance: DailyAllowance | undefined,
    settings: LearnerSettings | undefined,
  ): Promise<void> {
    if (session.status === "active") {
      const other = [...this.sessions.values()].find(
        (item) => item.status === "active" && item.id !== session.id,
      );
      if (other) throw new PersistenceError("Another session is already active.");
    }
    this.sessions.set(session.id, structuredClone(session));
    if (allowance) this.allowances.set(allowance.localDayKey, structuredClone(allowance));
    if (settings) this.settings = structuredClone(settings);
  }

  async saveSettings(settings: LearnerSettings): Promise<void> {
    this.settings = structuredClone(settings);
  }

  async commit(transition: RatingTransition): Promise<CommitResult> {
    const existing = this.eventsByPresentation.get(transition.event.presentationID);
    if (existing) return { kind: "alreadyCommitted", event: structuredClone(existing) };
    if (this.failNextSave) {
      this.failNextSave = false;
      throw new PersistenceError("Saving failed: injected failure");
    }
    this.eventsByID.set(transition.event.eventID, structuredClone(transition.event));
    this.eventsByPresentation.set(transition.event.presentationID, structuredClone(transition.event));
    this.states.set(transition.state.entryID, structuredClone(transition.state));
    if (transition.allowance) {
      this.allowances.set(transition.allowance.localDayKey, structuredClone(transition.allowance));
    }
    this.sessions.set(transition.session.id, structuredClone(transition.session));
    return { kind: "committed" };
  }

  async resetAll(): Promise<void> {
    this.states.clear();
    this.eventsByID.clear();
    this.eventsByPresentation.clear();
    this.sessions.clear();
    this.allowances.clear();
    this.settings = undefined;
  }
}
