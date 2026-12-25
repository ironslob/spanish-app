import "fake-indexeddb/auto";
import { describe, expect, it } from "vitest";
import { openIndexedDbStore } from "../src/persistence/indexedDbStore";
import { CalendarProvider, FixedClock, SequentialIDs } from "../src/services/clocks";
import { LearningService } from "../src/services/learningService";
import { makeCatalog, t0 } from "./support";

describe("IndexedDB store", () => {
  it("persists a rating across a new store connection and Start over returns to onboarding", async () => {
    const name = `vocabulary-web-test-${crypto.randomUUID()}`;
    const catalog = makeCatalog();
    const first = await openIndexedDbStore(name);
    const service = new LearningService(
      first,
      catalog,
      new FixedClock(t0),
      CalendarProvider.fixed("UTC"),
      new SequentialIDs(),
    );
    await service.chooseBeginner();
    await service.startPractice();
    const step = await service.currentStep();
    if (step.kind !== "card") throw new Error("expected card");
    await service.reveal(step.content.presentationID);
    await service.submitRating(step.content.presentationID, "knewIt");
    await service.endActiveSession();

    const second = await openIndexedDbStore(name);
    const resumed = new LearningService(
      second,
      catalog,
      new FixedClock(t0),
      CalendarProvider.fixed("UTC"),
      new SequentialIDs(),
    );
    expect((await resumed.home()).introduced).toBe(1);
    await resumed.startOver();
    expect((await resumed.home()).phase.kind).toBe("needsOnboarding");
  });
});
