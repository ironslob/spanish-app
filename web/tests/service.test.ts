import { describe, expect, it } from "vitest";
import { loadContent } from "../src/core/contentValidation";
import { MemoryLearningStore } from "../src/persistence/store";
import { CalendarProvider, FixedClock, SequentialIDs } from "../src/services/clocks";
import { LearningService } from "../src/services/learningService";
import { makeCatalog, t0 } from "./support";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";

function makeService(store = new MemoryLearningStore(), catalog = makeCatalog()) {
  return {
    store,
    service: new LearningService(
      store,
      catalog,
      new FixedClock(t0),
      CalendarProvider.fixed("UTC"),
      new SequentialIDs(),
    ),
  };
}

describe("LearningService", () => {
  it("loads the bundled vocabulary", () => {
    const manifest = JSON.parse(readFileSync(resolve("../content/vocabulary/manifest.json"), "utf8"));
    const entries = JSON.parse(readFileSync(resolve("../content/vocabulary/entries.json"), "utf8"));
    const loaded = loadContent(manifest, entries);
    expect(loaded.catalog.activeEntries.length).toBe(720);
    expect(loaded.report.invalidEntryIDs.size).toBe(0);
  });

  it("beginner onboarding starts at band 1 with no calibration states", async () => {
    const { service, store } = makeService();
    await service.chooseBeginner();
    const home = await service.home();
    expect(home.phase.kind).toBe("ready");
    expect(home.introduced).toBe(0);
    const snapshot = await store.loadSnapshot(makeCatalog());
    expect(snapshot.settings.activeBand).toBe(1);
  });

  it("rates a card only after reveal, saves before advancing, and ignores a duplicate presentation", async () => {
    const { service } = makeService();
    await service.chooseBeginner();
    await service.startPractice();
    const step = await service.currentStep();
    expect(step.kind).toBe("card");
    if (step.kind !== "card") return;
    expect(step.content.isRevealed).toBe(false);
    await expect(service.submitRating(step.content.presentationID, "knewIt")).rejects.toThrow();
    const revealed = await service.reveal(step.content.presentationID);
    expect(revealed.isRevealed).toBe(true);
    expect(await service.submitRating(step.content.presentationID, "knewIt")).toBe("committed");
    expect(await service.submitRating(step.content.presentationID, "forgot")).toBe("alreadyRecorded");
    const home = await service.home();
    expect(home.introduced).toBe(1);
  });

  it("a failed save leaves the card visible and a retry commits once", async () => {
    const { service, store } = makeService();
    await service.chooseBeginner();
    await service.startPractice();
    const step = await service.currentStep();
    if (step.kind !== "card") throw new Error("expected card");
    await service.reveal(step.content.presentationID);
    store.failNextSave = true;
    await expect(service.submitRating(step.content.presentationID, "knewIt")).rejects.toThrow();
    expect((await service.home()).introduced).toBe(0);
    expect(await service.submitRating(step.content.presentationID, "knewIt")).toBe("committed");
    expect((await service.home()).introduced).toBe(1);
  });

  it("calibration Already know is allowed before reveal and the check ends after 12 cards", async () => {
    const { service } = makeService();
    await service.startCalibration();
    for (let i = 0; i < 12; i += 1) {
      const step = await service.currentStep();
      expect(step.kind).toBe("card");
      if (step.kind !== "card") return;
      expect(step.content.counterText).toBe(`${i + 1} of 12`);
      await service.submitRating(step.content.presentationID, "alreadyKnow");
    }
    const done = await service.currentStep();
    expect(done.kind).toBe("finished");
    const home = await service.home();
    expect(home.phase.kind).toBe("ready");
    expect(home.introduced).toBe(12);
  });

  it("Start over clears progress and returns to the starting questions", async () => {
    const { service } = makeService();
    await service.chooseBeginner();
    await service.startPractice();
    const step = await service.currentStep();
    if (step.kind !== "card") throw new Error("expected card");
    await service.reveal(step.content.presentationID);
    await service.submitRating(step.content.presentationID, "knewIt");
    await service.endActiveSession();
    await service.startOver();
    const home = await service.home();
    expect(home.phase.kind).toBe("needsOnboarding");
    expect(home.introduced).toBe(0);
  });

  it("ending a session keeps completed reviews and leaves the current card unrated", async () => {
    const { service } = makeService();
    await service.chooseBeginner();
    await service.startPractice();
    const first = await service.currentStep();
    if (first.kind !== "card") throw new Error("expected card");
    await service.reveal(first.content.presentationID);
    await service.submitRating(first.content.presentationID, "knewIt");
    const second = await service.currentStep();
    if (second.kind !== "card") throw new Error("expected card");
    const summary = await service.endActiveSession();
    expect(summary?.uniqueItems).toBe(1);
    expect(summary?.endedEarly).toBe(true);
    expect((await service.home()).introduced).toBe(1);
  });

  it("completing a five-item session offers Practise more and starts another session the same day", async () => {
    const { service } = makeService();
    await service.chooseBeginner();
    await service.startPractice();
    for (let i = 0; i < 5; i += 1) {
      const step = await service.currentStep();
      if (step.kind !== "card") throw new Error("expected card");
      await service.reveal(step.content.presentationID);
      await service.submitRating(step.content.presentationID, "knewIt");
    }
    const done = await service.currentStep();
    expect(done.kind).toBe("finished");
    if (done.kind !== "finished") return;
    expect(done.summary.uniqueItems).toBe(5);
    expect(done.summary.newlyIntroduced).toBe(5);
    expect(done.summary.canPractiseMore).toBe(true);

    const home = await service.home();
    expect(home.phase).toEqual({
      kind: "ready",
      eligibility: { kind: "eligible", dueCount: 0, newAvailable: 5 },
    });

    expect(await service.startPractice()).toEqual({ kind: "started" });
    for (let i = 0; i < 5; i += 1) {
      const step = await service.currentStep();
      if (step.kind !== "card") throw new Error("expected card");
      await service.reveal(step.content.presentationID);
      await service.submitRating(step.content.presentationID, "knewIt");
    }
    const secondDone = await service.currentStep();
    expect(secondDone.kind).toBe("finished");
    expect((await service.home()).introduced).toBe(10);
  });
});
