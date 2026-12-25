import type { Rating, ReviewContext } from "./types";

export class SessionTransitionError extends Error {
  readonly kind: string;
  constructor(kind: string, message: string) {
    super(message);
    this.name = "SessionTransitionError";
    this.kind = kind;
  }

  static sessionNotActive() {
    return new SessionTransitionError("sessionNotActive", "The session is not active.");
  }
  static noCurrentPresentation() {
    return new SessionTransitionError("noCurrentPresentation", "There is no card waiting for an answer.");
  }
  static unknownPresentation(presentationID: string) {
    return new SessionTransitionError(
      "unknownPresentation",
      `Presentation ${presentationID} is not the current card.`,
    );
  }
  static answerNotRevealed() {
    return new SessionTransitionError("answerNotRevealed", "The answer must be revealed before rating.");
  }
  static ratingNotAllowed(rating: Rating, context: ReviewContext) {
    return new SessionTransitionError(
      "ratingNotAllowed",
      `Rating ${rating} is not allowed in the ${context} context.`,
    );
  }
  static invalidContext(context: ReviewContext, reason: string) {
    return new SessionTransitionError("invalidContext", `Invalid ${context} context: ${reason}`);
  }
  static missingLearningState(entryID: string) {
    return new SessionTransitionError("missingLearningState", `No learning state exists for ${entryID}.`);
  }
  static unknownEntry(entryID: string) {
    return new SessionTransitionError("unknownEntry", `Entry ${entryID} is not in the content.`);
  }
}

export class ContentError extends Error {
  readonly kind: string;
  constructor(kind: string, message: string) {
    super(message);
    this.name = "ContentError";
    this.kind = kind;
  }

  static undecodableManifest(detail: string) {
    return new ContentError("undecodableManifest", `The vocabulary manifest could not be read: ${detail}`);
  }
  static undecodableEntries(detail: string) {
    return new ContentError("undecodableEntries", `The vocabulary entries could not be read: ${detail}`);
  }
  static unsupportedSchemaVersion(version: number) {
    return new ContentError(
      "unsupportedSchemaVersion",
      `Vocabulary schema version ${version} is not supported by this app.`,
    );
  }
  static entryCountMismatch(declared: number, actual: number) {
    return new ContentError(
      "entryCountMismatch",
      `The manifest declares ${declared} entries but the file contains ${actual}.`,
    );
  }
  static invalidCalibration(problems: string[]) {
    return new ContentError("invalidCalibration", `The calibration list is invalid: ${problems.join("; ")}`);
  }
  static noUsableEntries() {
    return new ContentError("noUsableEntries", "No valid vocabulary entries are available.");
  }
}
