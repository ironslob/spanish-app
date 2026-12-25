import { LearningRules } from "./constants";
import { ContentError } from "./errors";
import type { VocabularyEntry, VocabularyManifest } from "./types";
import { ContentCatalog, SUPPORTED_SCHEMA_VERSION } from "./types";

export type IssueSeverity = "error" | "warning";

export interface ContentIssue {
  severity: IssueSeverity;
  entryID?: string;
  message: string;
}

export interface ContentValidationReport {
  issues: ContentIssue[];
  invalidEntryIDs: Set<string>;
  manifestErrors: ContentError[];
  activeCountByBand: Record<number, number>;
  activeWordCountByBand: Record<number, number>;
}

const ALLOWED_PARTS = new Set(["verb", "noun", "phrase"]);
const ARTICLES = ["el ", "la ", "los ", "las ", "un ", "una ", "unos ", "unas "];

export function normalisedPhrase(text: string): string {
  return text
    .toLowerCase()
    .replace(/[¿?¡!.,;:]/g, "")
    .trim()
    .split(/\s+/)
    .join(" ");
}

function blank(value: string): boolean {
  return value.trim().length === 0;
}

export function validateContent(
  entries: VocabularyEntry[],
  manifest: VocabularyManifest,
): ContentValidationReport {
  const issues: ContentIssue[] = [];
  const invalid = new Set<string>();
  const manifestErrors: ContentError[] = [];

  const entryError = (entry: VocabularyEntry, message: string) => {
    issues.push({ severity: "error", entryID: entry.id, message });
    invalid.add(entry.id);
  };
  const entryWarning = (entry: VocabularyEntry, message: string) => {
    issues.push({ severity: "warning", entryID: entry.id, message });
  };
  const collectionError = (message: string) => {
    issues.push({ severity: "error", message });
  };

  if (manifest.schemaVersion !== SUPPORTED_SCHEMA_VERSION) {
    manifestErrors.push(ContentError.unsupportedSchemaVersion(manifest.schemaVersion));
    collectionError(`Unsupported schema version ${manifest.schemaVersion}.`);
  }
  if (manifest.entryCount !== entries.length) {
    manifestErrors.push(ContentError.entryCountMismatch(manifest.entryCount, entries.length));
    collectionError(
      `Manifest entryCount ${manifest.entryCount} does not match ${entries.length} entries.`,
    );
  }

  const seen = new Map<string, number>();
  for (const entry of entries) seen.set(entry.id, (seen.get(entry.id) ?? 0) + 1);
  for (const [id, count] of seen) {
    if (count > 1) {
      issues.push({ severity: "error", entryID: id, message: `Duplicate ID (${count} entries).` });
      invalid.add(id);
    }
  }

  for (const entry of entries) {
    if (blank(entry.id)) entryError(entry, "Missing id.");
    if (/\s/.test(entry.id)) entryError(entry, "ID must not contain whitespace.");
    if (
      entry.id.toLowerCase() === entry.lemma.toLowerCase() ||
      entry.id.toLowerCase() === entry.displaySpanish.toLowerCase()
    ) {
      entryError(entry, "ID must not be the displayed Spanish term.");
    }
    if (blank(entry.lemma)) entryError(entry, "Missing lemma.");
    if (blank(entry.displaySpanish)) entryError(entry, "Missing displaySpanish.");
    if (!ALLOWED_PARTS.has(entry.partOfSpeech)) {
      entryError(
        entry,
        `Part of speech '${entry.partOfSpeech}' is not allowed; use verb, noun or phrase.`,
      );
    }
    if (entry.partOfSpeech === "phrase" && !entry.id.startsWith("ph-")) {
      entryError(entry, "Phrase IDs must start with 'ph-'.");
    }
    if (entry.partOfSpeech !== "phrase" && entry.id.startsWith("ph-")) {
      entryError(entry, "Only phrases may use the 'ph-' ID prefix.");
    }
    if (blank(entry.englishPrimary)) entryError(entry, "Missing primary English meaning.");
    if (entry.englishAlternatives.some(blank)) entryError(entry, "Blank alternative translation.");
    if (blank(entry.exampleSpanish)) entryError(entry, "Missing Spanish example.");
    if (blank(entry.exampleEnglish)) entryError(entry, "Missing English example translation.");
    if (entry.frontContext !== undefined && blank(entry.frontContext)) {
      entryError(entry, "Blank frontContext.");
    }
    if (entry.regionalNote !== undefined && blank(entry.regionalNote)) {
      entryError(entry, "Blank regionalNote.");
    }
    if (entry.band < LearningRules.minBand || entry.band > LearningRules.maxBand) {
      entryError(entry, `Band ${entry.band} is outside ${LearningRules.minBand}–${LearningRules.maxBand}.`);
    }
    if (entry.usefulnessRank < 1) entryError(entry, "Usefulness rank must be 1 or more.");
    if (blank(entry.provenance)) entryError(entry, "Missing provenance.");
    if (blank(entry.licence)) entryError(entry, "Missing licence.");
    if (entry.contentVersion < 1 || entry.contentVersion > manifest.contentVersion) {
      entryError(
        entry,
        `contentVersion ${entry.contentVersion} must be between 1 and the manifest's ${manifest.contentVersion}.`,
      );
    }
    if (
      entry.partOfSpeech === "noun" &&
      !ARTICLES.some((article) => entry.displaySpanish.toLowerCase().startsWith(article))
    ) {
      entryWarning(entry, "Noun display form normally includes its article.");
    }
    if (
      entry.frontContext &&
      entry.frontContext.toLowerCase().includes(entry.englishPrimary.toLowerCase()) &&
      !blank(entry.englishPrimary)
    ) {
      entryError(entry, "frontContext must not contain the English answer.");
    }
  }

  const active = entries.filter((entry) => !entry.isRetired && !invalid.has(entry.id));
  const ranks = new Map<string, string[]>();
  for (const entry of active) {
    const key = `${entry.band}#${entry.usefulnessRank}`;
    ranks.set(key, [...(ranks.get(key) ?? []), entry.id]);
  }
  for (const [key, ids] of ranks) {
    if (ids.length > 1) {
      for (const id of ids) {
        issues.push({
          severity: "error",
          entryID: id,
          message: `Usefulness rank ${key} is not unique within its band.`,
        });
        invalid.add(id);
      }
    }
  }

  const phraseTexts = new Map<string, string[]>();
  for (const entry of active.filter((item) => item.partOfSpeech === "phrase")) {
    const key = normalisedPhrase(entry.displaySpanish);
    phraseTexts.set(key, [...(phraseTexts.get(key) ?? []), entry.id]);
  }
  for (const ids of phraseTexts.values()) {
    if (ids.length > 1) {
      for (const id of ids) {
        issues.push({
          severity: "error",
          entryID: id,
          message: "Phrase text repeats another phrase.",
        });
        invalid.add(id);
      }
    }
  }

  const lemmaKeys = new Map<string, VocabularyEntry[]>();
  for (const entry of active.filter((item) => item.partOfSpeech !== "phrase")) {
    const key = `${entry.lemma.toLowerCase()}#${entry.partOfSpeech}`;
    lemmaKeys.set(key, [...(lemmaKeys.get(key) ?? []), entry]);
  }
  for (const group of lemmaKeys.values()) {
    if (group.length > 1) {
      const contexts = group.map((entry) => (entry.frontContext ?? "").toLowerCase());
      if (new Set(contexts).size !== group.length || contexts.includes("")) {
        for (const entry of group) {
          entryError(entry, "Lemma and part of speech repeat without a distinct frontContext.");
        }
      }
    }
  }

  const calibrationProblems: string[] = [];
  const byID = new Map<string, VocabularyEntry>();
  for (const entry of entries) {
    if (!byID.has(entry.id)) byID.set(entry.id, entry);
  }
  const allCalibration: string[] = [];
  for (let band = LearningRules.minBand; band <= LearningRules.maxBand; band += 1) {
    const ids = manifest.calibrationIDsByBand[String(band)] ?? [];
    allCalibration.push(...ids);
    if (ids.length !== LearningRules.calibrationCardsPerBand) {
      calibrationProblems.push(
        `band ${band} needs ${LearningRules.calibrationCardsPerBand} IDs, has ${ids.length}`,
      );
    }
    for (const id of ids) {
      const entry = byID.get(id);
      if (!entry) {
        calibrationProblems.push(`${id} does not exist`);
        continue;
      }
      if (entry.isRetired) calibrationProblems.push(`${id} is retired`);
      if (invalid.has(id)) calibrationProblems.push(`${id} is invalid`);
      if (entry.band !== band) {
        calibrationProblems.push(`${id} is band ${entry.band}, listed under band ${band}`);
      }
      if (entry.partOfSpeech === "phrase") {
        calibrationProblems.push(`${id} is a phrase; calibration cards are verbs and nouns`);
      }
    }
  }
  if (new Set(allCalibration).size !== allCalibration.length) {
    calibrationProblems.push("duplicate calibration IDs");
  }
  if (calibrationProblems.length > 0) {
    manifestErrors.push(ContentError.invalidCalibration(calibrationProblems));
    for (const problem of calibrationProblems) collectionError(`Calibration: ${problem}.`);
  }

  const activeCountByBand: Record<number, number> = {};
  const activeWordCountByBand: Record<number, number> = {};
  for (const entry of entries) {
    if (!entry.isRetired && !invalid.has(entry.id)) {
      activeCountByBand[entry.band] = (activeCountByBand[entry.band] ?? 0) + 1;
      if (entry.partOfSpeech === "verb" || entry.partOfSpeech === "noun") {
        activeWordCountByBand[entry.band] = (activeWordCountByBand[entry.band] ?? 0) + 1;
      }
    }
  }

  return { issues, invalidEntryIDs: invalid, manifestErrors, activeCountByBand, activeWordCountByBand };
}

function asString(value: unknown, field: string): string {
  if (typeof value !== "string") throw new Error(`${field} must be a string`);
  return value;
}

function asNumber(value: unknown, field: string): number {
  if (typeof value !== "number" || !Number.isFinite(value)) throw new Error(`${field} must be a number`);
  return value;
}

export function decodeManifest(raw: unknown): VocabularyManifest {
  if (!raw || typeof raw !== "object") throw ContentError.undecodableManifest("not an object");
  const value = raw as Record<string, unknown>;
  try {
    const calibration = value.calibrationIDsByBand;
    if (!calibration || typeof calibration !== "object") throw new Error("calibrationIDsByBand missing");
    const calibrationIDsByBand: Record<string, string[]> = {};
    for (const [band, ids] of Object.entries(calibration as Record<string, unknown>)) {
      if (!Array.isArray(ids) || ids.some((id) => typeof id !== "string")) {
        throw new Error(`calibration IDs for band ${band} are invalid`);
      }
      calibrationIDsByBand[band] = ids as string[];
    }
    return {
      schemaVersion: asNumber(value.schemaVersion, "schemaVersion"),
      contentVersion: asNumber(value.contentVersion, "contentVersion"),
      entryCount: asNumber(value.entryCount, "entryCount"),
      calibrationIDsByBand,
    };
  } catch (error) {
    throw ContentError.undecodableManifest(error instanceof Error ? error.message : String(error));
  }
}

export function decodeEntries(raw: unknown): VocabularyEntry[] {
  if (!Array.isArray(raw)) throw ContentError.undecodableEntries("not an array");
  try {
    return raw.map((item, index) => decodeEntry(item, index));
  } catch (error) {
    throw ContentError.undecodableEntries(error instanceof Error ? error.message : String(error));
  }
}

function decodeEntry(raw: unknown, index: number): VocabularyEntry {
  if (!raw || typeof raw !== "object") throw new Error(`entry ${index} is not an object`);
  const value = raw as Record<string, unknown>;
  const alternatives = value.englishAlternatives;
  if (!Array.isArray(alternatives) || alternatives.some((item) => typeof item !== "string")) {
    throw new Error(`entry ${index} has invalid englishAlternatives`);
  }
  const entry: VocabularyEntry = {
    id: asString(value.id, "id"),
    lemma: asString(value.lemma, "lemma"),
    displaySpanish: asString(value.displaySpanish, "displaySpanish"),
    partOfSpeech: asString(value.partOfSpeech, "partOfSpeech"),
    englishPrimary: asString(value.englishPrimary, "englishPrimary"),
    englishAlternatives: alternatives as string[],
    exampleSpanish: asString(value.exampleSpanish, "exampleSpanish"),
    exampleEnglish: asString(value.exampleEnglish, "exampleEnglish"),
    band: asNumber(value.band, "band"),
    usefulnessRank: asNumber(value.usefulnessRank, "usefulnessRank"),
    provenance: asString(value.provenance, "provenance"),
    licence: asString(value.licence, "licence"),
    contentVersion: asNumber(value.contentVersion, "contentVersion"),
    isRetired: value.isRetired === true,
  };
  if (typeof value.frontContext === "string") entry.frontContext = value.frontContext;
  if (typeof value.regionalNote === "string") entry.regionalNote = value.regionalNote;
  return entry;
}

export interface LoadedContent {
  catalog: ContentCatalog;
  report: ContentValidationReport;
}

export function loadContent(manifestRaw: unknown, entriesRaw: unknown): LoadedContent {
  const manifest = decodeManifest(manifestRaw);
  if (manifest.schemaVersion !== SUPPORTED_SCHEMA_VERSION) {
    throw ContentError.unsupportedSchemaVersion(manifest.schemaVersion);
  }
  const entries = decodeEntries(entriesRaw);
  const report = validateContent(entries, manifest);
  const first = report.manifestErrors[0];
  if (first) throw first;
  const usable = entries.filter((entry) => !report.invalidEntryIDs.has(entry.id));
  if (usable.length === 0) throw ContentError.noUsableEntries();
  return { catalog: new ContentCatalog(manifest, usable), report };
}
