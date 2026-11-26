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
The owner has confirmed this project is for personal use only and is not shared or published. The attribution below is kept so that sharing later stays possible. Making the repository public, or giving the app or data to anyone else, requires revisiting [ADR 0005](../../spec/decisions/0005-frequency-source-and-selection-method.md) first.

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
