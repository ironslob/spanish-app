import { describe, expect, it } from "vitest";
import { VOCABULARY_ATTRIBUTION } from "../src/attribution";

describe("Vocabulary attribution", () => {
  it("names the CC BY-SA source, OpenSubtitles and the lemma table", () => {
    expect(VOCABULARY_ATTRIBUTION).toContain("FrequencyWords by Hermit Dave");
    expect(VOCABULARY_ATTRIBUTION).toContain("OpenSubtitles 2018");
    expect(VOCABULARY_ATTRIBUTION).toContain("CC BY-SA 4.0");
    expect(VOCABULARY_ATTRIBUTION).toContain("lemmatization-lists by Michal Boleslav Měchura");
    expect(VOCABULARY_ATTRIBUTION).toContain("shared under CC BY-SA 4.0");
  });
});
