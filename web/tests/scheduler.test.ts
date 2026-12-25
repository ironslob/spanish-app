import { describe, expect, it } from "vitest";
import { schedule } from "../src/core/scheduler";
import { isEstablished } from "../src/core/types";
import { addMs, dayMs, makeState, t0 } from "./support";

describe("Scheduler v1", () => {
  it("covers first-rated and scheduled cases, including the interval cap", () => {
    const now = "2027-02-01T10:00:00Z";
    const first = schedule("e1-01", undefined, "knewIt", "new", now);
    expect(first.state.intervalDays).toBe(3);
    expect(first.state.dueAt).toBe(addMs(now, 3 * dayMs));

    const cases = [
      { interval: 3, rating: "knewIt" as const, expected: 6, streak: 2, lapse: 0 },
      { interval: 21, rating: "struggled" as const, expected: 10, streak: 0, lapse: 0 },
      { interval: 21, rating: "forgot" as const, expected: 1, streak: 0, lapse: 1 },
      { interval: 90, rating: "knewIt" as const, expected: 180, streak: 5, lapse: 0 },
      { interval: 180, rating: "knewIt" as const, expected: 180, streak: 10, lapse: 0 },
      { interval: 5, rating: "struggled" as const, expected: 2, streak: 0, lapse: 0 },
    ];
    for (const testCase of cases) {
      const state = makeState("e1-01", {
        interval: testCase.interval,
        streak: testCase.interval === 21 ? 3 : testCase.interval >= 90 ? 4 : 1,
        due: addMs(now, -dayMs),
        lapses: 2,
      });
      if (testCase.interval === 180) state.successfulScheduledStreak = 9;
      const result = schedule("e1-01", state, testCase.rating, "scheduled", now);
      expect(result.state.intervalDays).toBe(testCase.expected);
      expect(result.state.successfulScheduledStreak).toBe(testCase.streak);
      expect(result.state.lapseCount).toBe(2 + testCase.lapse);
      expect(result.state.dueAt).toBe(addMs(now, testCase.expected * dayMs));
    }
  });

  it("case 1: unseen Knew it is due in three elapsed days, ignoring DST", () => {
    const result = schedule("e1-01", undefined, "knewIt", "new", t0);
    expect(result.state.dueAt).toBe(addMs(t0, 3 * dayMs));
    const before = "2027-03-26T12:00:00Z";
    const dst = schedule("a", undefined, "knewIt", "new", before);
    expect(dst.state.dueAt).toBe("2027-03-29T12:00:00Z");
  });

  it("case 5: a retry never changes the long-term schedule", () => {
    const first = schedule("e1-01", undefined, "forgot", "new", t0);
    const retry = schedule("e1-01", first.state, "knewIt", "retry", addMs(t0, 120_000));
    expect(retry.state.intervalDays).toBe(1);
    expect(retry.state.dueAt).toBe(first.state.dueAt);
    expect(retry.state.successfulScheduledStreak).toBe(0);
    expect(retry.requestsRetry).toBe(false);
  });

  it("calibration Forgot does not request a retry", () => {
    const result = schedule("e1-01", undefined, "forgot", "calibration", t0);
    expect(result.requestsRetry).toBe(false);
    expect(result.state.intervalDays).toBe(1);
  });

  it("Already know is calibration-only and schedules like Knew it", () => {
    const result = schedule("e1-01", undefined, "alreadyKnow", "calibration", t0);
    expect(result.state.intervalDays).toBe(3);
    expect(result.state.successfulScheduledStreak).toBe(1);
    expect(() => schedule("e1-01", undefined, "alreadyKnow", "new", t0)).toThrow();
  });

  it("Established is derived and establishedAt is never cleared", () => {
    expect(isEstablished(makeState("a", { interval: 20, streak: 3, due: t0 }))).toBe(false);
    expect(isEstablished(makeState("a", { interval: 21, streak: 2, due: t0 }))).toBe(false);
    expect(isEstablished(makeState("a", { interval: 21, streak: 3, due: t0 }))).toBe(true);

    let state = schedule("a", undefined, "knewIt", "new", t0).state;
    let now = t0;
    for (let i = 0; i < 3; i += 1) {
      now = addMs(now, dayMs * state.intervalDays);
      state = schedule("a", state, "knewIt", "scheduled", now).state;
    }
    expect(state.intervalDays).toBe(24);
    expect(isEstablished(state)).toBe(true);
    const reached = state.establishedAt;
    now = addMs(now, dayMs * 24);
    const lapsed = schedule("a", state, "forgot", "scheduled", now).state;
    expect(isEstablished(lapsed)).toBe(false);
    expect(lapsed.establishedAt).toBe(reached);
  });
});
