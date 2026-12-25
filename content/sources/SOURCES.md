# Content sources
Recorded 26 November 2026, before any vocabulary was imported. Selection method: [ADR 0005](../../spec/decisions/0005-frequency-source-and-selection-method.md).

These files are development-time inputs. They are not bundled in the app.

## 1. Frequency list
| Field | Value |
|---|---|
| Name | FrequencyWords, Spanish, 2018 list (`content/2018/es/es_50k.txt`) |
| Author | Hermit Dave |
| Repository | https://github.com/hermitdave/FrequencyWords |
| Pinned commit | `bd9e23103f0a7f89b4c604ecf8638e6f62ee0211` (last commit touching the file, 14 February 2019) |
| Raw URL | https://raw.githubusercontent.com/hermitdave/FrequencyWords/bd9e23103f0a7f89b4c604ecf8638e6f62ee0211/content/2018/es/es_50k.txt |
| SHA-256 | `dcff3ad4316192f4dc4ff7d26e637c6ff314ef1ca0f3f720c5649018a71056c0` |
| Size | 50,000 lines, format `form count` |
| Upstream corpus | OpenSubtitles 2018 via OPUS (http://opus.nlpl.eu/OpenSubtitles2018.php); credit https://www.opensubtitles.org/ |
| Licence | CC BY-SA 4.0 for the content; MIT for the repository code (stated in the repository README) |
| Retrieved | 26 November 2026 |
| Unit | Surface forms, not lemmas |

## 2. Lemma table
| Field | Value |
|---|---|
| Name | lemmatization-lists, Spanish (`lemmatization-es.txt`) |
| Author | Michal Boleslav Měchura |
| Repository | https://github.com/michmech/lemmatization-lists |
| Pinned commit | `9c91fe43399664d7db70309f3655b47ae4ea62be` (11 May 2018) |
| Raw URL | https://raw.githubusercontent.com/michmech/lemmatization-lists/9c91fe43399664d7db70309f3655b47ae4ea62be/lemmatization-es.txt |
| SHA-256 | `6d3638c27bd9f6ee326e69c8ea7d04e9be589b1a8aaa376d307e5a9db6e94129` |
| Size | 497,560 lines, tab-separated `lemma form` (first line has a byte order mark) |
| Licence | Open Database Licence (ODbL) 1.0 (repository `LICENCE`) |
| Retrieved | 26 November 2026 |
| Note | The repository README says its lists draw on several upstream dictionaries and doesn't break down the Spanish sources. The table is used only at development time and is not shipped. |

## 3. Use, and attribution text (to carry with any shared derivative)
[ADR 0020](../../spec/decisions/0020-github-pages-publication.md) allows the web companion and its vocabulary JSON to be published on GitHub Pages. The attribution below is shown on the web Home screen. The owner made the repository public on 25 December 2026 so Pages could be enabled. Publishing the iPhone app still needs a further owner decision.

Word selection and ranking use FrequencyWords by Hermit Dave (https://github.com/hermitdave/FrequencyWords), built from OpenSubtitles 2018 (https://www.opensubtitles.org/, http://opus.nlpl.eu/OpenSubtitles2018.php), licensed CC BY-SA 4.0 (https://creativecommons.org/licenses/by-sa/4.0/). Forms were mapped to lemmas using lemmatization-lists by Michal Boleslav Měchura (ODbL 1.0). The vocabulary data in this repository is an adaptation; if it is ever shared, it must be shared under CC BY-SA 4.0. Changes: words were grouped by lemma, filtered to verbs and nouns, re-ranked for travel conversation and annotated with original translations and examples.

## 4. Considered and rejected
| Source | Reason |
|---|---|
| SUBTLEX-ESP | CC BY-NC-SA 4.0, non-commercial |
| ELELex (CEFRLex) | CC BY-NC-SA 4.0, non-commercial |
| RAE CREA frequency lists | No terms of use found; written texts 1975–2004 |
| Routledge frequency dictionary | Commercial |
| EsPal | No licence stated; no bulk download |
| wordfreq | Blended written sources; frozen at 2021 |

## 5. Still to be added during M1-T05
- `candidate-pool.csv`: the 10,000 most frequent lemmas with summed counts, built by the reproducible script.
- `selection-log.csv`: every candidate removed or labelled (`core`, `travel`, `other`), with the reason and any band move.

## 6. Notes from building the candidate pool (M1-T05)
- `scripts/build-candidate-pool.sh` rebuilds `candidate-pool.csv` (10,000 lemmas) from the two pinned files and fails on a checksum mismatch. Two runs produce the same file (SHA-256 `f094e886bd7ab2c606709c4c1019d9810d1bb9b1318524c1c771eb3981b77278` on 26 November 2026).
- **The lemma table is incomplete for stem-changing verbs.** It has no rows for forms such as `quiero`, `quieres`, `puedo` or `puede`, so those forms count as separate "lemmas" and verbs like `querer` (pool rank 1,557) and `poder` (rank 362) are understated. Pool ranks are therefore a guide, not an exact frequency order. This is not corrected in the prototype. The 600-entry pass (M3-T08) must add an explicit override list for stem-changing verbs before ranks are trusted.
- A form that is both an inflection and a lemma (for example `vino`) counts towards each candidate lemma, which can overstate rare readings. Senses for the 60 prototype entries were chosen by the AI drafter and are pending review (ADR 0002).
- **Prototype selection.** The 60 prototype entries are a representative sample chosen by travel scenario and learning priority, not a strict cut of the ranked pool. `selection-log.csv` records each entry's pool rank, label (`core` or `travel`) and reason. Four entries sit below the usual frequency range and are logged as such. The full ranking pass across the pool happens with the 600-entry expansion (M3-T08).

## 7. The 600-entry pass (M3-T08, 27 November 2026)
Owner direction: no reviewer for now; the drafting assistant chooses the verbs and nouns. Nothing in this pass is reviewed. Every new entry is `pending` in `content/review/review-log.json`, and the release profile still reports all 600 as unapproved (ADR 0002, product spec §7).

- **Scope.** 200 active entries per band across bands 1 to 3 (80 verbs and 120 nouns per band). Verbs and nouns only (ADR 0003). Travel-weighted (ADR 0004). Entries es-0001 to es-0060 are unchanged in wording; their band ranks were re-ordered so that `ser`, `estar`, `tener`, `ir`, `querer`, `hacer` and `poder` lead band 1. New IDs are es-0061 to es-0600.
- **How words were chosen.** The drafting assistant read the top 1,400 lemmas of `candidate-pool.csv` and chose conversational and travel verbs and nouns from them. Travel words that sit lower in the pool were checked against it individually. 460 of the 540 new lemmas appear in the pool; 80 were added by hand and are logged as "not in the 10,000-lemma candidate pool". Names, expletives, adjectives, adverbs, function words and inflected forms were not chosen.
- **Ordering.** Within each band the order is the drafter's judgement of everyday and travel use. Pool ranks were not used to order words, because the lemma table is wrong for stem-changing verbs (section 6).
- **Stem-changing verb override list.** The pool's ranks for these verbs are understated or missing, so their `poolRank` in `selection-log.csv` must not be read as frequency. They were chosen by hand: poder, querer, pensar, empezar, terminar, costar, encender, preferir, sentir, dormir, servir, doler, llover, volar, contar, probar, recordar, morir, conseguir, repetir, jugar, nevar, helar, atender, sugerir, sonar, reír, pedir, cerrar, entender, perder, encontrar, volver, mostrar, seguir, plus the irregulars decir, tener, venir, ir, ser, estar and hacer. `recomendar` is also stem-changing but is not in the pool.
- **Known gaps.** (1) `selection-log.csv` records the selected entries only. Pool candidates that were scanned and rejected are not logged one by one, so the M1-T05 requirement (every candidate removed or labelled) is still open. (2) Calibration cards (`manifest.json`) are unchanged. (3) The register (formal `usted` or informal `tú`) is mixed and needs a policy from the reviewer. (4) The 600 entries have not been checked for Spanish accuracy by a native speaker, and the release profile will fail until they are.
- **Sources and provenance.** Each new entry carries the provenance string "Selected from the FrequencyWords es 2018 pool or as a travel-relevant word ... pending review by a Spanish-competent reviewer." Nothing was copied from a commercial deck. Licence: CC BY-SA 4.0, as for the prototype.

## 8. Phrase class (ADR 0013 and ADR 0014, 27 November 2026)
- **Source.** The 120 phrases (`ph-0001` to `ph-0120`, 40 per band) are original drafting from the travel scenarios in product §7. No frequency list, dictionary or third-party text was used for them. Examples are original too. Chunks that contain a common verb form (for example "Quiero…", "Tengo…", "Hay…", "¿Puede…?") follow ADR 0014 and are phrases, not word entries.
- **Licence.** Each phrase records `licence: "CC BY-SA 4.0"` to match the word entries. This is an assumption made for consistency and is recorded in ADR 0013. The owner should confirm it before any sharing. The repository is private (ADR 0005).
- **Known gaps.** No native-speaker check; no register policy (formal `usted` or informal `tú`) beyond what the examples show. Phrases are listed in `selection-log.csv` with `poolRank` "not applicable (scenario-drafted)". The reviewer must check the phrase list with the word list before release.
