import { VOCABULARY_ATTRIBUTION } from "../attribution";
import { RATINGS, type Rating } from "../core/types";
import type { CardContent, HomeState, LearningService, SessionSummary } from "../services/learningService";

type Screen =
  | { kind: "home" }
  | { kind: "session" }
  | { kind: "summary"; summary: SessionSummary };

export function mountApp(root: HTMLElement, service: LearningService, excludedEntryCount: number) {
  const state = {
    screen: { kind: "home" } as Screen,
    home: undefined as HomeState | undefined,
    card: undefined as CardContent | undefined,
    message: undefined as string | undefined,
    busy: false,
    saving: false,
    saveFailed: false,
    pending: undefined as { presentationID: string; rating: Rating } | undefined,
    confirmStartOver: false,
  };

  const render = () => {
    root.replaceChildren();
    if (state.screen.kind === "home") root.append(homeView());
    else if (state.screen.kind === "session") root.append(cardView());
    else root.append(summaryView(state.screen.summary));
    if (state.confirmStartOver) root.append(startOverDialog());
  };

  const loadHome = async () => {
    try {
      state.home = await service.home();
      state.message = undefined;
    } catch {
      state.message = "Couldn't read your progress. Try again.";
    }
    render();
  };

  const enterSession = async () => {
    state.screen = { kind: "session" };
    state.saveFailed = false;
    state.pending = undefined;
    await loadCard();
  };

  const loadCard = async () => {
    try {
      const step = await service.currentStep();
      if (step.kind === "card") {
        state.card = step.content;
        state.screen = { kind: "session" };
      } else {
        state.screen = { kind: "summary", summary: step.summary };
        state.card = undefined;
      }
      state.message = undefined;
    } catch {
      state.message = "Couldn't load the next card.";
    }
    render();
  };

  const homeView = () => {
    const page = el("section", { className: "stack" });
    page.append(header("Today"));
    if (!state.home) {
      page.append(text("p", "Loading", "home.loading"));
      return page;
    }
    const home = state.home;
    if (home.phase.kind === "needsOnboarding") page.append(onboarding());
    else if (home.phase.kind === "activeSession") page.append(activeSession(home.phase.sessionKind));
    else page.append(stats(home), practice(home));
    page.append(button("Start over", "secondary", "home.startOver", () => {
      state.confirmStartOver = true;
      render();
    }, state.busy));
    if (state.message) page.append(text("p", state.message, "home.message"));
    if (excludedEntryCount > 0) {
      page.append(
        text(
          "p",
          `${excludedEntryCount} vocabulary entries were skipped because they are invalid.`,
          "home.excluded",
          "muted",
        ),
      );
    }
    page.append(text("p", VOCABULARY_ATTRIBUTION, "home.attribution", "muted attribution"));
    return page;
  };

  const onboarding = () => {
    const box = el("div", { className: "stack" });
    const question = text("h2", "How much Spanish do you know?", "onboarding.question");
    box.append(
      question,
      button("Beginner", "primary", "onboarding.beginner", async () => {
        await service.chooseBeginner();
        await loadHome();
      }),
      button("Know some Spanish", "secondary", "onboarding.knowSome", async () => {
        await service.startCalibration();
        await enterSession();
      }),
      text(
        "p",
        "Know some Spanish gives you 12 quick cards so that you start at a sensible level. It isn't a language test.",
        undefined,
        "muted",
      ),
    );
    return box;
  };

  const stats = (home: HomeState) => {
    const box = el("div", { className: "stack" });
    box.append(stat("Due now", home.due, "home.due"));
    box.append(stat("Introduced", home.introduced, "home.introduced"));
    box.append(stat("Established", home.established, "home.established"));
    return box;
  };

  const practice = (home: HomeState) => {
    const box = el("div", { className: "stack" });
    if (home.phase.kind !== "ready") return box;
    const eligibility = home.phase.eligibility;
    if (eligibility.kind === "eligible") {
      if (home.due === 0) {
        box.append(
          text("p", "Nothing due. Come back later or learn a few new words.", "home.emptyState"),
        );
      }
      box.append(practiseButton(true));
    } else if (eligibility.reason.kind === "allowanceUsedToday") {
      box.append(
        text(
          "p",
          "Today's practice is complete. Reviews will appear here when they are due.",
          "home.practiceComplete",
        ),
      );
      box.append(practiseButton(false));
    } else {
      box.append(
        text(
          "p",
          eligibility.reason.moreLocked
            ? "You have met all the items available at this level. Harder items unlock as your reviews go well, and reviews appear when they are due."
            : "You have met all the items that are available. Reviews will keep appearing when they are due.",
          "home.allIntroduced",
        ),
      );
      box.append(practiseButton(false));
    }
    return box;
  };

  const practiseButton = (enabled: boolean) =>
    button("Practise", "primary", "home.practise", async () => {
      const result = await service.startPractice();
      if (result.kind === "noEligibleWork") await loadHome();
      else await enterSession();
    }, !enabled || state.busy);

  const activeSession = (kind: "calibration" | "practice") => {
    const box = el("div", { className: "stack" });
    box.append(
      text(
        "p",
        kind === "calibration" ? "Your quick check is in progress." : "You have a session in progress.",
        "home.activeSession",
      ),
      button("Resume session", "primary", "home.resume", enterSession),
      button("End session", "secondary", "home.endSession", async () => {
        await service.endActiveSession();
        await loadHome();
      }),
    );
    return box;
  };

  const cardView = () => {
    const page = el("section", { className: "card-screen" });
    const card = state.card;
    page.append(header(card?.kind === "calibration" ? "Quick check" : "Practise"));
    if (!card) {
      if (state.message) {
        page.append(text("p", state.message), button("Try again", "secondary", undefined, loadCard));
      } else {
        page.append(text("p", "Loading", "card.loading"));
      }
      return page;
    }
    const body = el("div", { className: "card-body" });
    body.append(text("p", card.counterText, "card.counter", "muted"));
    const face = el("div", { className: "card-face" });
    face.dataset.testid = "card.front";
    face.append(text("p", card.entry.displaySpanish, undefined, "spanish"));
    if (card.entry.frontContext) face.append(text("p", card.entry.frontContext, "card.frontContext"));
    if (!card.isRevealed) {
      face.addEventListener("click", () => {
        void reveal();
      });
      face.tabIndex = 0;
      face.setAttribute("role", "button");
      face.setAttribute("aria-label", "Show the Spanish card");
    }
    body.append(face);
    if (card.isRevealed) body.append(back(card));
    if (state.message) body.append(text("p", state.message));
    page.append(body, controls(card));
    return page;
  };

  const back = (card: CardContent) => {
    const box = el("div", { className: "stack" });
    box.dataset.testid = "card.back";
    box.append(text("p", card.entry.englishPrimary, "card.answer", "answer"));
    if (card.entry.englishAlternatives.length > 0) {
      box.append(text("p", `Also: ${card.entry.englishAlternatives.join(", ")}`));
    }
    box.append(text("p", card.entry.exampleSpanish, undefined, "example"));
    box.append(text("p", card.entry.exampleEnglish));
    if (card.entry.regionalNote) box.append(text("p", card.entry.regionalNote, undefined, "muted"));
    return box;
  };

  const controls = (card: CardContent) => {
    const box = el("div", { className: "card-controls" });
    if (state.saveFailed) {
      box.append(text("p", "Your answer couldn't be saved.", "card.saveFailed"));
      box.append(button("Retry save", "primary", "card.retrySave", retrySave));
    }
    if (card.isRevealed) {
      const ratings = el("div", { className: "ratings" });
      ratings.append(
        rateButton(card.kind === "calibration" ? "Don't know" : "Forgot", "forgot"),
        rateButton("Struggled", "struggled"),
        rateButton("Knew it", "knewIt"),
      );
      box.append(ratings);
    } else {
      box.append(button("Show answer", "primary", "card.showAnswer", reveal, state.saving));
      if (card.kind === "calibration") {
        box.append(
          button("Already know", "secondary", "rating.alreadyKnow", () => rate("alreadyKnow"), state.saving || state.saveFailed),
        );
      }
    }
    if (card.kind === "calibration") {
      box.append(
        button("Skip and start simple", "secondary", "card.skipCalibration", endSession, state.saving),
      );
    }
    box.append(button("End session", "secondary", "card.endSession", endSession, state.saving));
    return box;
  };

  const rateButton = (label: string, rating: Rating) =>
    button(label, "secondary", `rating.${rating}`, () => rate(rating), state.saving || state.saveFailed);

  const reveal = async () => {
    const card = state.card;
    if (!card || card.isRevealed || state.saving) return;
    try {
      state.card = await service.reveal(card.presentationID);
      render();
    } catch {
      state.message = "Couldn't show the answer.";
      render();
    }
  };

  const rate = async (rating: Rating) => {
    const card = state.card;
    if (!card || state.saving || state.saveFailed) return;
    if (!card.isRevealed && rating !== "alreadyKnow") return;
    state.pending = { presentationID: card.presentationID, rating };
    await submitPending();
  };

  const retrySave = async () => {
    if (state.saving || !state.pending) return;
    await submitPending();
  };

  const submitPending = async () => {
    if (!state.pending) return;
    state.saving = true;
    state.saveFailed = false;
    render();
    try {
      await service.submitRating(state.pending.presentationID, state.pending.rating);
      state.pending = undefined;
      state.saving = false;
      await loadCard();
    } catch {
      state.saving = false;
      if (!state.pending) state.message = "Couldn't load the next card.";
      else state.saveFailed = true;
      render();
    }
  };

  const endSession = async () => {
    if (state.saving) return;
    try {
      const summary = await service.endActiveSession();
      if (summary) {
        state.screen = { kind: "summary", summary };
        state.card = undefined;
        render();
      }
    } catch {
      state.message = "Couldn't end the session.";
      render();
    }
  };

  const summaryView = (summary: SessionSummary) => {
    const page = el("section", { className: "stack" });
    page.append(header("Summary"));
    const headline =
      summary.kind === "calibration"
        ? "Quick check finished. Your answers are saved."
        : summary.endedEarly
          ? "Session ended. Your answers are saved."
          : "Session complete.";
    page.append(text("h2", headline, "summary.headline"));
    page.append(stat("Items practised", summary.uniqueItems, "summary.unique"));
    page.append(stat("New items", summary.newlyIntroduced, "summary.new"));
    for (const rating of RATINGS) {
      const count = summary.ratingCounts[rating];
      if (count && count > 0) page.append(stat(ratingLabel(rating, summary.kind), count, `summary.rating.${rating}`));
    }
    page.append(
      button("Done", "primary", "summary.done", async () => {
        state.screen = { kind: "home" };
        await loadHome();
      }),
    );
    if (summary.canPractiseMore) {
      page.append(
        button("Practise more", "secondary", "summary.practiseMore", async () => {
          state.screen = { kind: "home" };
          const result = await service.startPractice();
          if (result.kind === "noEligibleWork") await loadHome();
          else await enterSession();
        }),
      );
    }
    return page;
  };

  const startOverDialog = () => {
    const backdrop = el("div", { className: "dialog-backdrop" });
    const dialog = el("div", { className: "dialog stack" });
    dialog.setAttribute("role", "dialog");
    dialog.setAttribute("aria-labelledby", "start-over-title");
    const title = text("h2", "Start over?");
    title.id = "start-over-title";
    dialog.append(
      title,
      text(
        "p",
        "This deletes all saved progress, including any session in progress, and returns you to the starting questions. This can't be undone.",
      ),
      button("Delete progress", "danger", "home.startOver.confirm", async () => {
        state.confirmStartOver = false;
        try {
          await service.startOver();
          state.screen = { kind: "home" };
          await loadHome();
        } catch {
          state.message = "Couldn't clear your progress. Try again.";
          render();
        }
      }),
      button("Cancel", "secondary", "home.startOver.cancel", () => {
        state.confirmStartOver = false;
        render();
      }),
    );
    backdrop.append(dialog);
    return backdrop;
  };

  void loadHome();
}

function ratingLabel(rating: Rating, kind: SessionSummary["kind"]): string {
  if (rating === "forgot") return kind === "calibration" ? "Don't know" : "Forgot";
  if (rating === "struggled") return "Struggled";
  if (rating === "knewIt") return "Knew it";
  return "Already know";
}

function header(title: string) {
  const wrap = el("div", { className: "header" });
  wrap.append(text("h1", title));
  return wrap;
}

function stat(label: string, value: number, testId: string) {
  const row = el("div", { className: "row" });
  row.append(text("span", label), text("span", String(value), testId));
  return row;
}

function button(
  label: string,
  kind: "primary" | "secondary" | "danger",
  testId: string | undefined,
  onClick: () => void | Promise<void>,
  disabled = false,
) {
  const node = document.createElement("button");
  node.type = "button";
  node.className = kind;
  node.textContent = label;
  if (testId) node.dataset.testid = testId;
  node.disabled = disabled;
  node.addEventListener("click", () => {
    void onClick();
  });
  return node;
}

function text(tag: string, value: string, testId?: string, className?: string) {
  const node = document.createElement(tag);
  node.textContent = value;
  if (testId) node.dataset.testid = testId;
  if (className) node.className = className;
  return node;
}

function el(tag: string, options: { className?: string } = {}) {
  const node = document.createElement(tag);
  if (options.className) node.className = options.className;
  return node;
}
