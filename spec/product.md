# Product specification
Version 1.7 · 26 December 2026
Amended from 1.6 by the owner: §5 and §6, to remove the daily practice limit so learners can start unlimited sessions per day, with up to five new items per session ([ADR 0021](decisions/0021-unlimited-daily-practice.md)). Amended from 1.5 by the owner: the web companion may be published on GitHub Pages, with CC BY-SA attribution ([ADR 0020](decisions/0020-github-pages-publication.md)). Amended from 1.4 by the owner: §2 and §3, to add a personal web companion that stays in line with the iPhone app ([ADR 0019](decisions/0019-web-companion.md)). Amended from 1.3 by the owner: §5, to add Start over, which clears stored progress and returns to the starting questions ([ADR 0018](decisions/0018-start-over-clears-progress.md)). Amended from 1.2 by the owner: §4, so the quick check ends after 12 cards and offers Don't know for a word that may never have been known ([ADR 0017](decisions/0017-calibration-dont-know-no-retries.md)). Amended from 1.1 by the owner: §3, §7 and §9, to add fixed travel phrases ([ADR 0013](decisions/0013-phrases-class.md), [ADR 0014](decisions/0014-conjugated-chunks.md)). Amended from 1.0 by the owner: §1, §2, §7, §8 and §9, to focus the app on conversational Spanish for travel. See [ADR 0003](decisions/0003-content-composition-verbs-nouns.md), [ADR 0004](decisions/0004-product-focus-travel-conversation.md) and [ADR 0005](decisions/0005-frequency-source-and-selection-method.md).

## 1. Purpose
Help an English-speaking learner build the conversational Spanish vocabulary needed for travel, while maintaining recall of previously introduced words. The app selects what to practise next, combining due reviews with a small number of new items.

The central experience is: see Spanish, attempt recall, reveal English, rate recall, continue. Progress means remembering more vocabulary across time, not simply viewing more cards.

## 2. Target user and principles
Initial user: Matt, an adult with some A1–A2 Spanish who wants to strengthen the vocabulary he needs for conversation while travelling. Support complete beginners too.

- One primary action: Practise.
- Native iPhone experience; fully usable offline after installation.
- A personal web companion may offer the same loop in a browser. It uses the same vocabulary and learning rules, keeps its own local progress, and does not sync with the iPhone. It may be hosted on GitHub Pages. That site is public to anyone with the URL, and Home shows the vocabulary attribution.
- Self-assessed recall, not a claim of objectively verified knowledge.
- Reviews take precedence over expansion.
- Keep sessions manageable and allow stopping at any point.
- No punitive streaks, competitive scoring or overdue-work guilt.
- British English translations; broadly useful Spanish, with regional variants labelled.
- Content is chosen for travel conversation: common words first, and travel-relevant words ahead of equally common words that matter less on a trip.

## 3. Scope
MVP includes bundled vocabulary (verbs, nouns and fixed travel phrases), onboarding, flashcards, per-item spaced review, automatic new-item selection, persisted sessions and simple progress.

Exclude accounts, cloud sync, backend, subscriptions, advertisements, AI generation at runtime, chat, grammar lessons, conjugation exercises, speech recognition, pronunciation audio, typed answers, multiple choice, reverse English-to-Spanish cards, custom decks, imports, notifications, social features and Android apps. Do not implement scaffolding for these. A personal web companion is in scope and must stay in line with the iPhone app ([ADR 0019](decisions/0019-web-companion.md)).

A user may finish all available content; show that accurately and continue due reviews. Never invent additional vocabulary.

## 4. Onboarding
Ask once: “How much Spanish do you know?” with Beginner and Know some Spanish.
- Beginner starts with band 1 and no calibration.
- Know some Spanish receives 12 calibration cards: four from each of the first three difficulty bands, ordered from easier to harder. Use fixed curated calibration IDs in the content manifest.
- Cards use the normal reveal. “Already know” is available only during calibration, before reveal; it has the scheduling effect of Knew it. After reveal, a calibration card offers Don’t know, Struggled and Knew it. Don’t know is stored as Forgot and has the same schedule; it is the rating for a word the learner may never have known. Calibration does not repeat a card in the same session.
- Calibration establishes a starting selection band: start at band 3 if at least 3/4 cards were Knew it in both bands 1 and 2; otherwise band 2 if at least 3/4 band-1 cards were Knew it; otherwise band 1. Skipped/incomplete bands do not qualify.
- Every rated calibration item receives a normal schedule; no unsampled items are marked known.
- Offer “Skip and start simple”, preserving completed ratings and starting at band 1.
- Calibration samples are not a CEFR assessment. Resume interrupted calibration.

## 5. Screens and interaction
### Home
Show Practise, due item count, Introduced count and Established count. Established has the precise operational definition in architecture.md; do not label it “mastered”.
Use neutral empty-state copy: “Nothing due. Come back later or learn a few new words.”
Practise is available whenever due items or unseen items in unlocked bands exist.
Start over is available from Home. It asks for confirmation, then deletes all saved progress, including any session in progress, and returns to the starting questions. Cancelling keeps progress unchanged.

### Flashcard
Front: Spanish term with article where applicable. Add a short Spanish disambiguating context only if needed to identify the intended sense. No English answer in front content or its accessibility labels.
Tap the card or an explicit Show answer button to reveal.
Back: primary English meaning, accepted alternative translations where useful, one short Spanish example and its English translation, and a regional note only where necessary.
Rating buttons become available only after reveal: Forgot, Struggled, Knew it. During calibration those buttons are Don’t know, Struggled and Knew it.
Rating saves and advances. Disable repeat taps while saving.
Show presentation count, such as “7 of up to 20”. An explicit End session action is always available.
Do not auto-rate on revealing, waiting, exiting or backgrounding.

### Summary
Show unique items practised, newly introduced items, rating counts and a neutral completion message. Repeated presentations do not increase the unique-item count. Offer Done and, when eligible work remains, Practise more.
Normal session target is 20 rated presentations, including repeats. Sessions may end earlier when no eligible card remains.

## 6. Learning behaviour
- All schedules operate per vocabulary sense, not per spelling.
- Forgotten items can return later in the session, with at least three other rated presentations between appearances. Never immediately repeat the same card.
- Each practice session introduces up to five new items; there is no daily limit on sessions or new items. Calibration is exempt ([ADR 0021](decisions/0021-unlimited-daily-practice.md)).
- A backlog should pause new cards in that session, without forcing a long session.
- When nothing is due and every item in unlocked bands has been introduced, wait until reviews are due; do not review items ahead of schedule.
- Knowing a word once never removes it from future review.
- Words introduced at easier levels continue to be reviewed after the selection band increases.
- Within a band, select by curated usefulness rank, then stable ID.
- Difficulty bands are vocabulary progression groupings, not claims about the learner's CEFR level.

## 7. Content
Prototype: 60 reviewed verb and noun entries, at least 20 per band across three bands.
MVP release: 600 reviewed verb and noun entries, 200 per band. These are sensible initial scope limits; extending the content is a later content release.
Fixed travel phrases are additional to those verb-and-noun counts, and stay within the one-third mix cap below ([ADR 0013](decisions/0013-phrases-class.md)).
Content is the most common verbs and nouns of conversational Spanish, ranked towards travel. Every entry is a verb, a noun or a phrase. Phrases are fixed travel formulae a traveller uses as a unit (for example "La cuenta, por favor"), chosen by scenario, and are capped at one third of each band's active entries, so verbs and nouns remain the core. Conjugated verb forms appear only inside phrases, never as word entries. Adjectives and adverbs are not part of the MVP content. Travel-relevant areas include getting around, accommodation, eating and drinking, shopping and money, directions, time and schedules, health and asking for help. General high-frequency verbs and nouns that any conversation needs (for example ser, estar, tener, ir) are included and rank highly. Avoid filling the collection with trivial inflections or obscure words.

Word selection starts from a documented, openly licensed frequency list of spoken Spanish ([ADR 0005](decisions/0005-frequency-source-and-selection-method.md)). Example sentences are set in travel situations where the sense allows.

Every entry includes a stable sense ID, lemma (the infinitive for verbs), display form, part of speech (verb, noun or phrase), primary meaning, example pair, difficulty band, usefulness rank and provenance/licence metadata. Nouns normally include their article. Separate meanings need distinct examples and, where necessary, a disambiguating front cue.
A Spanish-competent reviewer must approve the release vocabulary, including its travel relevance. AI assistance in preparation does not replace review. Do not copy commercial decks without rights.

## 8. Acceptance and product success
An installed app supports a full session in aeroplane mode, remembers progress after relaunch, reintroduces a forgotten item, schedules known items further away, introduces controlled new vocabulary and moves to harder vocabulary after the defined evidence threshold.

Product evaluation: can Matt practise for roughly five minutes without choosing a deck or planning a lesson, and does the chosen mix feel useful for travel? Five minutes is an experience goal, not a timer or promised duration.

## 9. Deliberate limitations
Self-report may overstate recall. Recognition in Spanish does not establish ability to produce Spanish. Phrases cover fixed formulae such as greetings and polite requests, but the app does not teach grammar or conjugation, so it supports recall of useful phrases rather than replacing a course. Frequency in subtitles is a proxy for spoken Spanish, not a measure of what a traveller needs. The initial scheduler is transparent and rule-based; it is not a trained personal memory model. Uninstalling without a usable device backup may lose progress. These limits do not justify expanding MVP scope.

