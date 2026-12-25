# ADR 0005: Frequency source and selection method
Status: Accepted · 26 November 2026 · Source chosen by the implementation agent through research, as the owner delegated
Revisited 25 December 2026 by [ADR 0020](0020-github-pages-publication.md): the web companion and its vocabulary JSON may be published on GitHub Pages under CC BY-SA 4.0 with attribution. The owner later made the repository public so Pages could be enabled.

## Context
[ADR 0003](0003-content-composition-verbs-nouns.md) requires a conversational frequency list with a licence that allows the content to ship in the app. [ADR 0004](0004-product-focus-travel-conversation.md) requires the ranking to favour travel conversation. The owner asked the agent to choose the list through research. Details of the files used are in [content/sources/SOURCES.md](../../content/sources/SOURCES.md).

## Options considered
| Source | Corpus | Unit | Licence | Verdict |
|---|---|---|---|---|
| FrequencyWords Spanish 2018 (hermitdave) | OpenSubtitles 2018, spoken dialogue | surface forms | CC BY-SA 4.0 (content), MIT (code) | Chosen |
| SUBTLEX-ESP | film subtitles | surface forms | CC BY-NC-SA 4.0 | Rejected: non-commercial |
| ELELex (CEFRLex) | textbooks and graded readers | lemmas by CEFR level | CC BY-NC-SA 4.0 | Rejected: non-commercial |
| RAE CREA lists | written texts 1975–2004 | forms | no terms found | Rejected: no stated right to redistribute, and written rather than spoken |
| Routledge frequency dictionary | corpus | lemmas | commercial book | Rejected: product §7 forbids copying commercial material without rights |
| EsPal | web and subtitles | forms with lemma and POS | none stated, no bulk download | Rejected: no licence or bulk data |
| wordfreq | blended sources frozen at 2021 | surface forms | Apache (code), CC BY-SA 4.0 (data) | Not chosen: blended written sources and a Python package, so less conversational and harder to reproduce |

## Decision
1. **Frequency source:** FrequencyWords Spanish list `content/2018/es/es_50k.txt`, pinned to commit `bd9e23103f0a7f89b4c604ecf8638e6f62ee0211` with the SHA-256 recorded in `content/sources/SOURCES.md`. It reflects spoken dialogue.
2. **Lemmatisation:** the list contains surface forms, so each form is mapped to its dictionary form with `lemmatization-es.txt` from michmech/lemmatization-lists (ODbL 1.0), pinned to commit `9c91fe43399664d7db70309f3655b47ae4ea62be`. Form frequencies are summed per lemma. Without this, one verb such as `hablar` is scattered across dozens of rows.
3. **Selection pool:** the 10,000 most frequent lemmas. A travel-essential verb or noun below that cut may be admitted by the drafter, with a logged reason (for example `reservar` sits at form rank 13,900 but matters on a trip).
4. **Steps**, performed by a reproducible script that verifies the pinned checksums, followed by drafting:
   - drop function words, proper nouns, interjections, discourse markers, offensive forms and inflected duplicates
   - keep verbs and nouns only; the drafter assigns each sense its part of speech
   - label each remaining candidate `core` (needed in any conversation), `travel` (frequent in travel situations, with a one-line reason) or `other`
5. **Ordering:** `core` and `travel` candidates first, by lemma frequency; `other` candidates only if the first two groups cannot fill the target counts. The reviewer may reorder, and the reviewed order ships as `usefulnessRank`.
6. **Bands:** difficulty bands are assigned from this order in tiers (band 1 holds the first tier, then band 2, then band 3), with 200 entries per band for the release and the first 20 of each band for the prototype. The drafter may move an entry between bands when it is clearly harder or easier to learn than its rank suggests, and logs the reason. Bands remain progression groupings, not CEFR claims (product §6).
7. **Use and licence:** the owner originally confirmed the app was for personal use only, with nothing published or distributed. [ADR 0020](0020-github-pages-publication.md) later allowed the web companion and its vocabulary JSON to be published on GitHub Pages. CC BY-SA 4.0 obligations apply to that shared vocabulary. Each entry's `licence` field is `CC BY-SA 4.0`, because the word selection derives from a CC BY-SA source, and the attributions stay in `SOURCES.md` so that sharing later remains possible. Only entries that the drafter wrote (lemmas, translations, examples, our own ranks and bands) are bundled; the source list, its counts and the lemma table are never bundled in the app. The `<CONTENT_LICENCE>` placeholder is retired.
8. **Development-time only:** the pinned source files and the candidate pool are used for selection and are not bundled in the app.

## Consequences
- **Travel words are low in a subtitle list.** In the pinned data `cuenta` is at form rank 262, `habitación` 496, `hotel` 764, `pagar` 775, `aeropuerto` 2,069, `billete` 3,981 and `reservar` 13,900. A plain frequency cut would miss several of them, which is why steps 3 to 5 are explicit.
- **Subtitles skew towards film and television dialogue**, including violence, crime and romance, and most of the corpus is dubbed from English. The `travel` and `core` labels and the reviewer's ranking correct for this.
- **Sharing changes the position.** Making the repository public, giving the iPhone app to anyone else, or any public release beyond ADR 0020 would still mean sharing a CC BY-SA 4.0 adaptation. ADR 0020 covers the GitHub Pages publication of the web companion and shows attribution on Home.
- **The lemma table's upstream sources are mixed** (it draws on several dictionaries, per its README). It is used only at development time and not shipped, which limits exposure. The drafter records any surprising lemma mappings.
- **Reproducibility:** because both inputs are pinned by commit and checksum, the candidate pool can be rebuilt exactly, and a checksum mismatch fails the script.
- If a better openly licensed, lemmatised, spoken Spanish list appears, switching is a new ADR; entries already approved keep their IDs.
