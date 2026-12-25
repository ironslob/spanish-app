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
import type { CommitResult, LearningStore } from "./store";
import { PersistenceError } from "./store";

const DB_NAME = "vocabulary-web";
const DB_VERSION = 1;
const SETTINGS_KEY = "learner";

type StoreName = "states" | "events" | "sessions" | "allowances" | "settings";

export async function openIndexedDbStore(name = DB_NAME): Promise<IndexedDbLearningStore> {
  const db = await openDatabase(name);
  return new IndexedDbLearningStore(db);
}

function openDatabase(name: string): Promise<IDBDatabase> {
  return new Promise((resolve, reject) => {
    let request: IDBOpenDBRequest;
    try {
      request = indexedDB.open(name, DB_VERSION);
    } catch (error) {
      reject(new PersistenceError(`The learning store could not be opened: ${String(error)}`));
      return;
    }
    request.onupgradeneeded = () => {
      const db = request.result;
      if (!db.objectStoreNames.contains("states")) db.createObjectStore("states", { keyPath: "entryID" });
      if (!db.objectStoreNames.contains("events")) {
        const events = db.createObjectStore("events", { keyPath: "eventID" });
        events.createIndex("presentationID", "presentationID", { unique: true });
        events.createIndex("sessionID", "sessionID", { unique: false });
      }
      if (!db.objectStoreNames.contains("sessions")) db.createObjectStore("sessions", { keyPath: "id" });
      if (!db.objectStoreNames.contains("allowances")) {
        db.createObjectStore("allowances", { keyPath: "localDayKey" });
      }
      if (!db.objectStoreNames.contains("settings")) db.createObjectStore("settings");
    };
    request.onsuccess = () => resolve(request.result);
    request.onerror = () =>
      reject(new PersistenceError(`The learning store could not be opened: ${request.error?.message ?? "unknown"}`));
  });
}

function requestToPromise<T>(request: IDBRequest<T>): Promise<T> {
  return new Promise((resolve, reject) => {
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error ?? new Error("IndexedDB request failed"));
  });
}

export class IndexedDbLearningStore implements LearningStore {
  private queue: Promise<unknown> = Promise.resolve();
  failNextSave = false;

  constructor(private readonly db: IDBDatabase) {}

  private serial<T>(work: () => Promise<T>): Promise<T> {
    const run = this.queue.then(work, work);
    this.queue = run.then(
      () => undefined,
      () => undefined,
    );
    return run;
  }

  private async withTx<T>(
    stores: StoreName[],
    mode: IDBTransactionMode,
    work: (tx: IDBTransaction) => Promise<T>,
  ): Promise<T> {
    const tx = this.db.transaction(stores, mode);
    const done = new Promise<void>((resolve, reject) => {
      tx.oncomplete = () => resolve();
      tx.onerror = () => reject(tx.error ?? new Error("IndexedDB transaction failed"));
      tx.onabort = () => reject(tx.error ?? new Error("IndexedDB transaction aborted"));
    });
    try {
      const result = await work(tx);
      await done;
      return result;
    } catch (error) {
      try {
        tx.abort();
      } catch {
        // already finished
      }
      if (error instanceof PersistenceError) throw error;
      throw new PersistenceError(`Saving failed: ${error instanceof Error ? error.message : String(error)}`);
    }
  }

  loadSnapshot(catalog: ContentCatalog): Promise<LearningSnapshot> {
    return this.serial(() =>
      this.withTx(["states", "events", "allowances", "settings"], "readonly", async (tx) => {
        const statesList = (await requestToPromise(tx.objectStore("states").getAll())) as LearningState[];
        const events = (await requestToPromise(tx.objectStore("events").getAll())) as ReviewEvent[];
        const allowancesList = (await requestToPromise(
          tx.objectStore("allowances").getAll(),
        )) as DailyAllowance[];
        const settings =
          ((await requestToPromise(tx.objectStore("settings").get(SETTINGS_KEY))) as LearnerSettings | undefined) ??
          defaultSettings();
        const states: Record<string, LearningState> = {};
        for (const state of statesList) states[state.entryID] = state;
        const allowances: Record<string, DailyAllowance> = {};
        for (const allowance of allowancesList) allowances[allowance.localDayKey] = allowance;
        return { catalog, states, settings, allowances, events };
      }),
    );
  }

  loadActiveSession(): Promise<SessionState | undefined> {
    return this.serial(() =>
      this.withTx(["sessions"], "readonly", async (tx) => {
        const sessions = (await requestToPromise(tx.objectStore("sessions").getAll())) as SessionState[];
        const active = sessions.filter((session) => session.status === "active");
        if (active.length > 1) throw new PersistenceError("Another session is already active.");
        return active[0];
      }),
    );
  }

  loadSession(id: string): Promise<SessionState | undefined> {
    return this.serial(() =>
      this.withTx(["sessions"], "readonly", async (tx) => {
        return (await requestToPromise(tx.objectStore("sessions").get(id))) as SessionState | undefined;
      }),
    );
  }

  event(forPresentationID: string): Promise<ReviewEvent | undefined> {
    return this.serial(() =>
      this.withTx(["events"], "readonly", async (tx) => {
        return (await requestToPromise(
          tx.objectStore("events").index("presentationID").get(forPresentationID),
        )) as ReviewEvent | undefined;
      }),
    );
  }

  events(forSessionID: string): Promise<ReviewEvent[]> {
    return this.serial(() =>
      this.withTx(["events"], "readonly", async (tx) => {
        const events = (await requestToPromise(
          tx.objectStore("events").index("sessionID").getAll(forSessionID),
        )) as ReviewEvent[];
        return events.sort((a, b) => (isEventOrderedBefore(a, b) ? -1 : 1));
      }),
    );
  }

  saveSession(
    session: SessionState,
    allowance: DailyAllowance | undefined,
    settings: LearnerSettings | undefined,
  ): Promise<void> {
    return this.serial(() =>
      this.withTx(["sessions", "allowances", "settings"], "readwrite", async (tx) => {
        if (session.status === "active") {
          const sessions = (await requestToPromise(tx.objectStore("sessions").getAll())) as SessionState[];
          const other = sessions.find((item) => item.status === "active" && item.id !== session.id);
          if (other) throw new PersistenceError("Another session is already active.");
        }
        await requestToPromise(tx.objectStore("sessions").put(session));
        if (allowance) await requestToPromise(tx.objectStore("allowances").put(allowance));
        if (settings) await requestToPromise(tx.objectStore("settings").put(settings, SETTINGS_KEY));
      }),
    );
  }

  saveSettings(settings: LearnerSettings): Promise<void> {
    return this.serial(() =>
      this.withTx(["settings"], "readwrite", async (tx) => {
        await requestToPromise(tx.objectStore("settings").put(settings, SETTINGS_KEY));
      }),
    );
  }

  commit(transition: RatingTransition): Promise<CommitResult> {
    return this.serial(() =>
      this.withTx(["events", "states", "allowances", "sessions"], "readwrite", async (tx) => {
        const existing = (await requestToPromise(
          tx.objectStore("events").index("presentationID").get(transition.event.presentationID),
        )) as ReviewEvent | undefined;
        if (existing) return { kind: "alreadyCommitted", event: existing };
        if (this.failNextSave) {
          this.failNextSave = false;
          throw new PersistenceError("Saving failed: injected failure");
        }
        await requestToPromise(tx.objectStore("events").add(transition.event));
        await requestToPromise(tx.objectStore("states").put(transition.state));
        if (transition.allowance) {
          await requestToPromise(tx.objectStore("allowances").put(transition.allowance));
        }
        await requestToPromise(tx.objectStore("sessions").put(transition.session));
        return { kind: "committed" };
      }),
    );
  }

  resetAll(): Promise<void> {
    return this.serial(() =>
      this.withTx(["states", "events", "sessions", "allowances", "settings"], "readwrite", async (tx) => {
        await requestToPromise(tx.objectStore("states").clear());
        await requestToPromise(tx.objectStore("events").clear());
        await requestToPromise(tx.objectStore("sessions").clear());
        await requestToPromise(tx.objectStore("allowances").clear());
        await requestToPromise(tx.objectStore("settings").clear());
      }),
    );
  }
}
