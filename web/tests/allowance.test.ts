import { describe, expect, it } from "vitest";
import { dailyCeiling } from "../src/core/allowance";
import { dueEntryIDs } from "../src/core/queue";
import { addMs, dayMs, makeEvent, Sim, t0 } from "./support";

function events(knew: number, total: number, context: "new" | "scheduled" | "retry" | "calibration" = "scheduled") {
  return Array.from({ length: total }, (_, index) =>
    makeEvent(index + 1, addMs(t0, index * 60_000), index < knew ? "knewIt" : "forgot", context),
  );
}

describe("Daily allowance", () => {
  it("case 8 and the 0.60 / 0.80 boundaries", () => {
    expect(dailyCeiling(events(0, 9))).toBe(5);
    expect(dailyCeiling(events(5, 10))).toBe(0);
    expect(dailyCeiling(events(6, 10))).toBe(2);
    expect(dailyCeiling(events(8, 10))).toBe(5);
    expect(dailyCeiling(events(12, 20))).toBe(2);
    expect(dailyCeiling(events(16, 20))).toBe(5);
    expect(dailyCeiling(events(0, 12, "retry"))).toBe(5);
    expect(dailyCeiling(events(0, 12, "calibration"))).toBe(5);
  });

  it("case 9: a new local day resets the allowance", () => {
    const sim = new Sim();
    sim.runSession("2027-01-04T09:00:00Z");
    expect(sim.snapshot.allowances["2027-01-04"]?.introducedEntryIDs.length).toBe(5);
    expect(sim.start("2027-01-04T20:00:00Z")).toBe(false);
    expect(sim.start("2027-01-05T09:00:00Z")).toBe(true);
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
