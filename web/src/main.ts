import { loadContent } from "./core/contentValidation";
import { openIndexedDbStore } from "./persistence/indexedDbStore";
import { CalendarProvider, RandomIDs, SystemClock } from "./services/clocks";
import { LearningService } from "./services/learningService";
import { mountApp } from "./ui/app";

const root = document.querySelector<HTMLElement>("#app");
if (!root) throw new Error("Missing #app");

async function boot(target: HTMLElement) {
  target.innerHTML = `<p class="muted" data-testid="launch.loading">Loading</p>`;
  try {
    const vocabularyBase = `${import.meta.env.BASE_URL}vocabulary/`;
    const [manifestResponse, entriesResponse] = await Promise.all([
      fetch(`${vocabularyBase}manifest.json`),
      fetch(`${vocabularyBase}entries.json`),
    ]);
    if (!manifestResponse.ok || !entriesResponse.ok) {
      throw new Error("The bundled vocabulary files could not be read.");
    }
    const loaded = loadContent(await manifestResponse.json(), await entriesResponse.json());
    let store;
    try {
      store = await openIndexedDbStore();
    } catch (error) {
      showProblem(
        target,
        "Your progress can't be opened",
        `${error instanceof Error ? error.message : String(error)}\n\nYour saved progress hasn't been moved or deleted. Restart the app, and if this keeps happening restore from a backup.`,
      );
      return;
    }
    const service = new LearningService(
      store,
      loaded.catalog,
      new SystemClock(),
      CalendarProvider.system(),
      new RandomIDs(),
    );
    mountApp(target, service, loaded.report.invalidEntryIDs.size);
  } catch (error) {
    showProblem(
      target,
      "The vocabulary can't be loaded",
      `${error instanceof Error ? error.message : String(error)}\n\nYour saved progress hasn't been changed.`,
    );
  }
}

function showProblem(target: HTMLElement, title: string, message: string) {
  target.innerHTML = "";
  const section = document.createElement("section");
  section.dataset.testid = "launch.problem";
  const heading = document.createElement("h1");
  heading.textContent = title;
  const body = document.createElement("p");
  body.className = "problem";
  body.textContent = message;
  section.append(heading, body);
  target.append(section);
}

void boot(root);
