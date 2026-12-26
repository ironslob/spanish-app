import { describe, expect, it } from "vitest";
import { newItemsIntroducedInSession, remainingSessionNewItemAllowance } from "../src/core/allowance";
import { dueEntryIDs, evaluateEligibility, makeSession } from "../src/core/queue";
import { newSession } from "../src/core/types";
import { addMs, dayMs, makeCatalog, makeEvent, makeState, Sim, t0, utc } from "./support";

describe("Session new-item allowance", () => {
  it("allows unlimited sessions in one local day, each introducing up to five new items", () => {
    const sim = new Sim();
    const first = sim.runSession("2027-01-04T09:00:00Z");
    expect(first.map((event) => event.entryID)).toEqual(["e1-01", "e1-02", "e1-03", "e1-04", "e1-05"]);

    const second = sim.runSession("2027-01-04T12:00:00Z");
    expect(second.map((event) => event.entryID)).toEqual(["e1-06", "e1-07", "e1-08", "e1-09", "e1-10"]);

    const third = sim.runSession("2027-01-04T20:00:00Z");
    expect(third.map((event) => event.entryID)).toEqual(["e1-11", "e1-12", "e1-13", "e1-14", "e1-15"]);

    expect(new Set(sim.snapshot.allowances["2027-01-04"]?.introducedEntryIDs ?? []).size).toBe(15);
    expect(Object.keys(sim.snapshot.states).length).toBe(15);
  });

  it("poor recall never lowers the per-session limit or blocks practice", () => {
    const sim = new Sim();
    for (let index = 0; index < 12; index += 1) {
      const id = `e1-${String(index + 1).padStart(2, "0")}`;
      sim.snapshot.states[id] = makeState(id, { interval: 1, streak: 0, due: addMs(t0, dayMs) });
      sim.snapshot.events.push(
        makeEvent(index + 1, addMs(t0, index * 60_000), "forgot", "scheduled", id),
      );
    }
    const later = addMs(t0, 3_600_000);
    expect(evaluateEligibility(sim.snapshot, later, utc)).toEqual({
      kind: "eligible",
      dueCount: 0,
      newAvailable: 5,
    });
    const eventsForSession = sim.runSession(later);
    expect(eventsForSession.filter((event) => event.context === "new").length).toBe(5);
  });

  it("a stored daily allowance with zero ceiling or five items does not block practice", () => {
    const sim = new Sim();
    sim.snapshot.allowances["2027-01-04"] = {
      localDayKey: "2027-01-04",
      timezoneIdentifier: "UTC",
      allowanceCeiling: 0,
      introducedEntryIDs: ["e1-01", "e1-02", "e1-03", "e1-04", "e1-05"],
    };
    expect(evaluateEligibility(sim.snapshot, t0, utc)).toEqual({
      kind: "eligible",
      dueCount: 0,
      newAvailable: 5,
    });
    expect(sim.runSession(t0).length).toBe(5);
  });

  it("retries and calibration events do not count towards the session new-item limit", () => {
    const sim = new Sim();
    const session = newSession("30000000-0000-0000-0000-000000000001", "practice", t0, 20, []);
    sim.snapshot.events = [
      makeEvent(1, t0, "forgot", "new", "e1-01"),
      makeEvent(2, addMs(t0, 60_000), "knewIt", "retry", "e1-01"),
      makeEvent(3, addMs(t0, 120_000), "knewIt", "calibration", "e1-02"),
      {
        ...makeEvent(4, addMs(t0, 180_000), "knewIt", "new", "e1-03"),
        sessionID: "30000000-0000-0000-0000-000000000002",
      },
    ];
    expect(newItemsIntroducedInSession(session.id, sim.snapshot.events)).toBe(1);
    expect(remainingSessionNewItemAllowance(session, sim.snapshot)).toBe(4);
  });

  it("waits until reviews are due once all unlocked items have been introduced", () => {
    const sim = new Sim(makeCatalog(5));
    expect(sim.runSession(t0).length).toBe(5);
    const result = makeSession(sim.snapshot, addMs(t0, 3_600_000), utc, sim.ids);
    expect(result).toEqual({
      kind: "noEligibleWork",
      reason: { kind: "allAvailableIntroduced", moreLocked: true },
    });
    // Three days later, the reviews are due and practice resumes.
    const dueAgain = addMs(t0, 3 * dayMs + 60_000);
    expect(evaluateEligibility(sim.snapshot, dueAgain, utc)).toEqual({
      kind: "eligible",
      dueCount: 5,
      newAvailable: 0,
    });
  });
});

describe("Queue and sessions", () => {
  it("case 6: a session never produces a 21st rating", () => {
    const sim = new Sim();
    const later = addMs(t0, 10 * dayMs);
    for (let index = 1; index <= 25; index += 1) {
      const id = `e1-${String(index).padStart(2, "0")}`;
      sim.snapshot.states[id] = {
        entryID: id,
        introducedAt: t0,
        lastReviewedAt: t0,
        dueAt: addMs(later, -dayMs),
        intervalDays: 3,
        lifetimeRatings: 1,
        lapseCount: 0,
        successfulScheduledStreak: 1,
        lastRating: "knewIt",
        schedulerVersion: 1,
      };
    }
    const eventsForSession = sim.runSession(later);
    expect(eventsForSession.length).toBe(20);
  });

  it("with 21 due items a session introduces zero new entries", () => {
    const sim = new Sim();
    const now = addMs(t0, 6 * dayMs);
    for (let index = 1; index <= 21; index += 1) {
      const id = index <= 20 ? `e1-${String(index).padStart(2, "0")}` : "e2-01";
      sim.snapshot.states[id] = {
        entryID: id,
        introducedAt: t0,
        lastReviewedAt: t0,
        dueAt: addMs(now, -dayMs),
        intervalDays: 1,
        lifetimeRatings: 1,
        lapseCount: 1,
        successfulScheduledStreak: 0,
        lastRating: "forgot",
        schedulerVersion: 1,
      };
    }
    expect(dueEntryIDs(sim.snapshot, now).length).toBe(21);
    const eventsForSession = sim.runSession(now);
    expect(eventsForSession.length).toBe(20);
    expect(eventsForSession.every((event) => event.context !== "new")).toBe(true);
  });

  it("a missed month carries overdue reviews forward in sessions of 20", () => {
    const sim = new Sim();
    for (let i = 0; i < 6; i += 1) sim.runSession(addMs(t0, i * dayMs));
    const back = addMs(t0, 40 * dayMs);
    const eventsForSession = sim.runSession(back);
    expect(eventsForSession.length).toBe(20);
    expect(eventsForSession.every((event) => event.context === "scheduled")).toBe(true);
  });

  it("never rates the same card twice in a row", () => {
    const sim = new Sim();
    const eventsForSession = sim.runSession(t0, "forgot");
    for (let i = 1; i < eventsForSession.length; i += 1) {
      expect(eventsForSession[i]?.entryID).not.toBe(eventsForSession[i - 1]?.entryID);
    }
  });
});
