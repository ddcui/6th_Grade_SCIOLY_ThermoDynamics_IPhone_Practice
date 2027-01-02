# HeatLab

Science Olympiad study for iPhone with an offline catalog and optional cloud AI generation. The bundled catalog includes 11 thermodynamics units, 26 flashcards and 481 multiple-choice problems, including 165 adapted from or inspired by sample competition tests and 280 keyed questions from the local test workbook, plus 104 AI-generated questions in the AI-generated questions bank. Today links to Learn, Cards, Practice and Progress. Each day offers a rotating lesson, practice drawn at random from the whole event bank, and due flashcards. The app saves the lesson and five questions for that date. Progress counts first attempts by concept and lists missed questions with solutions.

Learn and the curriculum map show an explanation, a worked example and a short summary for each bundled unit. Personalized lessons use the unit summary when the saved text lacks a summary heading.

## Choose a SciOly topic

1. Tap **Explore topics** on the HeatLab title page, then **Choose topics** under **My topics**.
2. Turn on any combination of Division B and C events, then tap **Done**.
3. Tap a saved event to open its study program. Tap **Topics** from any study tab to return.

Use **Edit topics** to add or remove shortcuts. The app remembers your choices and the last division you browsed on this device. Removing a shortcut keeps your progress and notes.

To try a quick check, choose [Division B](https://www.soinc.org/events/2027-division-b-events) or [Division C](https://www.soinc.org/events/2027-division-c-events) below **My topics**. Browse the 23 events in that division by category or search by name. Tap an event to open its study program directly. The quick check at the top of **Today** shows the question and lesson; tap **Check your answer** to reveal the explanation.

Each new local study date gets a different lesson from the previous assignment. Unfinished units come first, starting with the least recently assigned. The last unfinished unit alternates with review. After all units are complete, reviews rotate through the curriculum. Skipped dates create no assignments.

Today counts six tasks. Finish the lesson and submit an answer to each of the five daily questions. A first submission counts even when incorrect. Retries, browsing, flashcards and quick checks add no extra credit. The Progress tab tracks first-attempt accuracy and unique units finished across days.

## Learner profiles

A device can hold several profiles. Each profile has its own lessons, cards, scores, notes, mistake notebook, weekly tests and topic choices. The title page shows the signed-in profile with a greeting, its avatar and grade. **Create profile** adds one. **Choose profile** lists the profiles on the device. **Switch profile** returns to that list from the title page or from Progress. **Explore topics** signs in to the profile used last, or asks which one to use.

A profile holds a name of 1 to 30 characters, a grade from 4 to 12 (6 by default), an avatar chosen from eight symbols, the competition division (B or C), an optional competition day, a daily study goal of 10 to 60 minutes in steps of 5, an optional team name, and up to five favorite events. Today shows the countdown, the goal beside the tasks done, and the favorites. Favorites appear first in My topics. Saving the profile sets the division Topics browses to the profile's division and adds the favorites to My topics. **Edit profile** on the title page, or the profile button on Today and Progress, changes these settings.

Profiles are stored only on this device. The name is not sent to the AI tutor or added to notes. Each profile’s progress is kept in its own folder, so switching profiles never shows another profile’s results. Division and My topics are saved per profile too. Topic colors are shared by the device. Resetting an event’s progress does not remove it. Deleting a profile removes its progress and requires device authentication. Installs from before profiles keep their progress: on first launch it moves into a profile named after the saved profile, or “Main profile”. See [PROFILE_SCOPE.md](docs/PROFILE_SCOPE.md) for scope and decisions.

## Random tests

From Today or Practice, choose a question bank under **Random test**.

- **Real SciOly questions** draws from past tests, including questions adapted for multiple choice. Expand an answer after submitting to see its source. Thermodynamics has 413 questions. Remote Sensing has 109, Water Quality 98, Anatomy and Physiology 93, Designer Genes 54, Chemistry Lab 39, Circuit Lab 28, Dynamic Planet 33, Astronomy 24, Meteorology 10, Disease Detectives 5, Rocks and Minerals 5 and Solar System 5. Other events show an availability message. The 32 original questions inspired by past tests stay outside both random banks.
- **AI-generated questions** draws from about 100 AI-generated questions bundled with each event (95 to 104 each; Thermodynamics has 104), plus any Cloud AI questions you save. Bundled questions work offline. Connect the Cloud AI tutor in Progress to generate three more at a time. Each batch uses the event curriculum and topic performance through the daily gateway. New questions stay available until the test page closes. Daily assignments and scores are independent.

Real SciOly starts with 36 random questions and uses the full bank in events with fewer than 36. AI-generated tests start with 10 questions. Choose any length from one to the number of questions in that bank, then tap **Start test**. Each test draws questions without replacement. Use Previous and Next to change answers. On the last question, **Go to unanswered** finds skipped questions. Submit once all questions have answers, then expand any result to review the solution.

Past questions and saved AI questions work offline. Generating new questions requires a connection. Closing the test clears the session. Scores stay separate from daily progress and weekly challenges.

## Event notes

Open an event and tap **Notes** on Today or Learn. Tap **New note**, type a title, then tap the page to write. The title wraps onto up to four lines; a line break there moves to the body. Select words to apply bold, italic, underline or strikethrough. The **Text style** menu sets Normal text, Heading or Subheading for the paragraph. **Bulleted list** and **Numbered list** turn the paragraph into a list item, and pressing Return on an empty item ends the list. Undo and redo apply to the body during editing. Changes save automatically on the device. Tap Done to finish saving and return to the list. Delete a note with **Delete note** in the editor, or by swiping left or long-pressing it in the list.

Search titles and text within the event. The most recently edited note appears first. Each row shows the full title, the text and the word count. Swipe a note left, or long-press it, to **Duplicate** it; the copy is titled “Copy of …” and keeps its formatting. Share sends a plain text copy through the iPhone share sheet. Resetting an event’s study progress also deletes its notes. Notes use the same app lock as progress and stay out of cloud study requests. Formatting is stored with each note, and notes saved before headings, lists and strikethrough existed open without change.

## Check the interface

- Create two profiles with different grades and divisions. Study in one, switch to the other from Progress, and confirm its progress and My topics are separate. Turn on app lock, switch back, and confirm that authentication is required. Delete the second profile and confirm the first still opens.

- In airplane mode, create a note with a formula and a bold word. Undo and redo an edit. Tap Done and reopen the app. Check the formatting, search by a word in the body, share a text copy, then switch events and verify the first event’s note is absent.

- Choose a Division B event and a Division C event. Open each from My topics and return with Topics. Relaunch and check both shortcuts. Remove one and reopen it through the catalog to verify saved progress.

- Switch divisions and search for an event. Reveal a quick check, return to Topics and open Thermodynamics. Confirm that viewing a lesson leaves today’s count unchanged. Finish it and check that the count rises by one.

- On a small iPhone, open Today, finish the lesson and reveal a card. Choose Again and check that the card returns at the end of the session.
- Answer incorrectly, retry correctly, then reopen the app. Check the original score and notebook entry under Progress.
- Rotate the device and increase text to an accessibility size. Check that study tiles and rating buttons stack, long prompts wrap, and all actions remain reachable by scrolling.
- Check light and dark appearance and use VoiceOver to read the diagram and answer feedback.

## Run on iPhone Simulator

Open HeatLab.xcodeproj in full Xcode with an iOS 17 or newer simulator installed. Select the HeatLab scheme and an iPhone simulator, then press Command-R. The app compiles the storage source directly and bundles Source/Storage/schema.sql and catalog.json. SwiftUI, Foundation and SQLite3 come from the SDK. The bundled study experience requires no package downloads, credentials or backend services. Cloud AI uses an optional separate gateway.

For a physical device, add an ignored Config/Local.xcconfig with your signing values.

    DEVELOPMENT_TEAM = YOUR_TEAM_ID
    PRODUCT_BUNDLE_IDENTIFIER = your.unique.HeatLab

## Verify storage on macOS

From the repository root with Swift 5.9 or newer and Python 3, run

    swift run StorageChecks
    python3 docs/test_schema.py
    python3 -B -m unittest discover -s server

Package.swift builds the shared storage code and a command-line check. It uses a disposable database. The iPhone app keeps one folder per profile inside its container, at Application Support/HeatLab/learners/<profile-id>/, with one SQLite file per event and the profile list in Application Support/HeatLab/learners.json. A single actor serializes access. On first launch the schema transaction creates version 1, then applies migrations through version 6 for saved daily lessons, personalized content, weekly tests, five-question assignments and event notes. A saved three-question day keeps its original questions and scores. The next new study date gets five. Existing progress and question IDs are preserved. Subsequent launches reject unknown versions. Add numbered upgrade migrations before changing the deployed schema.

## Local backend

The iPhone calls [StudyAPI](Source/Storage/StudyAPI.swift) directly. A device can hold several profiles, and each StudyAPI instance opens one profile’s store for one event. There is no HTTP listener, remote account or sync. All study operations return a refreshed Study snapshot.

| API | Behavior |
|---|---|
| StudyAPI(topic:learner:) | Open one event’s store for one profile. Other profiles’ files are never opened. |
| LearnerRegistry.create(profile) | Add a profile with its own folder. Names are trimmed. Details are checked by LearnerProfile. |
| LearnerRegistry.saveProfile(profile, for:) | Save a profile’s details and update its name in the list. |
| LearnerRegistry.remove(id) | Delete a profile’s folder, list entry and per-profile settings. The app requires device authentication first. |
| start() | Authenticate when app lock is on, open storage and load today’s set. |
| perform(.load, day:) | Refresh the current local date, questions, due cards, notebook and scores. |
| perform(.finish, day:) | Record the first completion of the day’s assigned lesson. |
| perform(.rate(card, rating), day:) | Schedule an available card. Ratings 0, 1 and 2 mean Again, Hard and Got it. Again allows one extra review per session. |
| perform(.answer(problem, choice, attempt), day:) | Use stable string problem IDs, zero-based choice indices and one-based attempt numbers. Matching replays return saved progress. Conflicting replays and skipped attempts fail. |
| perform(.reset, day:) | Require device authentication, clear the event’s notes and learner history in one transaction and create a fresh daily set. Clear personalized generated content and weekly assessments, retain bundled content and app lock settings. |
| setAppLock(enabled) | Authenticate before changing the local lock preference. |
| lock() | Drop the session and invalidate pending results. |

Use the snapshot’s day for writes. On a stale date, reload before submitting again. Errors leave the UI free to retry. A failed transaction rolls back. A completed write can persist even if the session closes before the UI receives its result.

App lock is optional and off initially. Under Progress, enable it to require device authentication at launch and after backgrounding. Anyone who can authenticate as the device owner can unlock the app. Reset requires both the confirmation dialog and device authentication even when app lock is off. Devices without a configured authentication method cannot enable the lock or reset through the app.

StorageChecks uses isolated databases and simulated authentication outcomes. On an iPhone, verify enrollment and cancellation, background and relaunch behavior, passcode fallback and reset on disposable test data.

## Expand the study catalog

Edit [catalog.json](Source/Storage/catalog.json) to add concepts in curriculum order, each with a stable ID, title, lesson, cards, and problems linked to those cards. Each multiple-choice problem includes its own ID, prompt, choices, zero-based correctIndex and explanation. The app validates and imports content transactionally into SQLite. Keep existing IDs and their content immutable because saved answers refer to those IDs. Use new IDs for new material.

Daily practice draws five distinct questions from the event’s whole bundled catalog, the same way a random test does: unseen questions come first, then the least recently assigned, in random order. SQLite saves the set and its order for the local date. Difficulty adapts after three attempts per concept. A generated lesson and question can be added before the student finishes the lesson or answers a question that day, then the assigned set stays fixed. Due flashcards are shown before unseen cards from the current or completed lessons.


Extra practice adds two optional questions in Today and Practice. After finishing an offline lesson, the student receives two bundled questions when available. Cloud lessons include a prediction and an application question. HeatLab saves each extra answer and shows the explanation. These questions are excluded from required tasks, accuracy, the mistake notebook and review scheduling.

## Cloud AI setup

The bundled curriculum works immediately. To enable personalized generation, deploy the [gateway](server/main.py) behind HTTPS with token authentication (the [Dockerfile](server/Dockerfile) is in the `server` directory). Set these environment variables using the host's secret settings.

- `FREE_AI_API_KEY` — set this gateway secret to your [Free.ai API key](https://free.ai/account/?tab=api). The gateway sends requests to `POST https://api.free.ai/v1/chat/` with the model in `FREE_AI_MODEL`. Free.ai takes priority when both provider keys are set. If the daily allowance runs out, HeatLab uses offline study. Free.ai does not document a JSON mode, so the gateway reads the JSON object from the reply and then applies the same content checks as for OpenAI.
- `FREE_AI_MODEL` — optional free.ai model id, defaults to `qwen7b`. Check the id against your account at [free.ai/models](https://free.ai/models/) before relying on it.
- `OPENAI_API_KEY` — optional alternative for OpenAI with API billing enabled. Set only when using OpenAI.
- `HEATLAB_TOKEN` — a long random access token for your family’s gateway.
- `OPENAI_MODEL` — optional OpenAI-only model override, defaults to `gpt-6.3-astra`.
- `PORT` — optional HTTP port behind the host’s HTTPS proxy, defaults to 8080.
- `GATEWAY_DAILY_LIMIT` — optional cap on AI generations per UTC day, defaults to 20. The count is kept in memory, so a restart resets it.

On iPhone open **Progress → Cloud AI tutor**, enter the deployed HTTPS endpoint (the base URL or the URL ending in `/daily`) and gateway access token once, then tap **Save cloud connection**. After that, opening Thermodynamics loads personalized daily material automatically. **Check connection** checks the gateway token and requests the Free.ai model list or the configured OpenAI model. Generate a daily lesson to verify provider credentials and generation end to end. The iPhone Keychain stores the gateway token (`HEATLAB_TOKEN`). Keep the provider key exclusively on the server. Requests contain the selected curriculum text, example prompts, and aggregate scores for relevant concepts. No student name or full answer history is required.

Opening Thermodynamics for the first time each study day requests one age-appropriate lesson and one daily practice question and two optional questions about the lesson, adapted to the student's level. The finished lesson and practice progress are saved locally. While a request is running, Today and daily lesson/practice show progress, with an option to use the offline plan. If the cloud service is unavailable, HeatLab shows the connection error and uses the bundled curriculum. The student can retry a failed generation before starting the day’s study. The gateway checks response structure and the app verifies topic, difficulty, uniqueness of choices, and answer bounds. Generated explanations and scientific answers may still need review.

### Deploy on Render

1. Push the branch containing [render.yaml](render.yaml) to your Git provider. In the Render dashboard, choose **New → Blueprint**, connect the repository and select that branch.
2. Review the free Docker web service and enter `OPENAI_API_KEY` and `HEATLAB_TOKEN` when prompted. Generate a separate token with `openssl rand -hex 32` and save it for the iPhone. Apply the Blueprint. Render supplies `PORT`.
3. Open `https://<your-service>.onrender.com/healthz` using the assigned hostname. A running gateway returns `{"status": "ok"}` without contacting OpenAI. An unauthenticated request to `/health` should return HTTP 401.
4. Save the base HTTPS URL and `HEATLAB_TOKEN` in **Progress → Cloud AI tutor** and tap **Check connection**. If needed, set `OPENAI_MODEL` in Render to a structured-output model available to your account. Open Thermodynamics on a fresh study day to verify generation.

The first request after [Render spins down a free instance](https://render.com/docs/free#spinning-down-on-idle) can take about a minute. The app allows 90 seconds for a connection check and 135 seconds for generation. You can choose offline study while waiting.

### Deploy the gateway as a Docker container

The repository includes [render.yaml](render.yaml), a Render Blueprint for the gateway (see [Deploy on Render](#deploy-on-render)). To use another host, build [server/Dockerfile](server/Dockerfile) as a container on any host that provides HTTPS and secret environment variables.

1. Set `HEATLAB_TOKEN` to a separate random value, for example the output of `openssl rand -hex 32`, and save it for the iPhone. Set `FREE_AI_API_KEY` or `OPENAI_API_KEY`. The gateway refuses to start without a provider key.
2. Start the container. It runs `python main.py` and listens on `PORT` (default 8080). Put it behind the host's HTTPS proxy.
3. Check the deployment with `GET /health` and `Authorization: Bearer <HEATLAB_TOKEN>`. A valid token returns `{"status": "ready"}` after the gateway confirms the provider model is reachable. A missing or wrong token returns HTTP 401.
4. Save the base HTTPS URL and `HEATLAB_TOKEN` in **Progress → Cloud AI tutor** and tap **Check connection**. If needed, set `OPENAI_MODEL` to a structured-output model available to your account. Open Thermodynamics on a fresh study day to verify generation.

The app’s connection check times out after 20 seconds. If a host that sleeps when idle is slow to wake, wait for it to respond and tap **Check connection** again. Offline study remains available.

## Competition practice and weekly assessments

The sample question bank covers all 135 transcribed question rows in the supplied local workbook, which indexes Belleville 2019 Divisions B and C, the standalone Thermodynamics Test, Boyceville Invitational (December 2018), and Cobra Invitational Division B (January 2019). The 20 repeated Belleville Division C rows share their Division B questions; four additional Division C questions provide advanced practice. The separate Boyceville Invite Word test is also covered, including its temperature conversion and phase subquestions. Short answers and drawing tasks are adapted to scored multiple-choice exercises. Local diagram descriptions are included in question prompts, including phase diagrams, heating curves, pressure-volume graphs and experimental setups. Ambiguous questions are clarified, and incorrect keys are corrected from the relevant physics. The catalog also includes 32 original practice questions inspired by the [2018 Tiger Invitational](https://www.scio.ly/practice-tests/ec696316-aaf4-4d84-ab1a-1b8d2a30291c) and [2019 University of Georgia Invitational](https://www.scio.ly/practice-tests/aa945298-425d-400d-abeb-d36f5a18943d), both Division C. They use Division B-relevant concepts, with new examples, values and explanations. Six include self-contained text descriptions of heating curves, pressure-volume graphs or a piston. The original figures were unavailable, so these descriptions use newly constructed diagrams and values. Calculation answers use the provided or explicitly stated constants and rounded values. Stable sample IDs identify the source. The curriculum map records completed units, shows difficulty and first-attempt accuracy per concept, and keeps a mistake notebook.

Weekly challenge is available from Today or Practice. It selects up to ten questions across studied concepts, saves the current week's assignment and answer selections, and shows correct answers and worked explanations after submission. Submitted scores remain in Progress. Weekly tests are untimed in this release. Use a deployed gateway and a disposable study database to verify cloud generation end-to-end on a device.

## Work log

### 2026-12-28 — Topic colors, Mistakes tab and weekly challenge

**Topic colors.** Each event has one of 32 colors, chosen from the drop-down **Color** menu in the study program's toolbar or from the drop-down on its Progress tab. The choice is saved on the device in `HeatLab.topicColors`; events without a choice get a stable default, and Thermodynamics defaults to orange. [TopicStyle.swift](Source/App/TopicStyle.swift) holds the swatches, the tinted panel, the page wash and the drop-down color menu. Commits `e69c539`, `3aea315` and `2f14234` apply the color to the study screens and topic list. Pages are no longer plain black or white: panels and page backgrounds carry the topic color, with separate dark-mode shades.

**Mistakes tab.** The mistake notebook is a separate tab, and Progress no longer contains it. Commit `17673b8`.

**Weekly challenge.** A new event has only one started unit, which supplies nine questions. The weekly test now widens to all units when the started units cannot supply ten questions. Commit `afb7689` includes this change.

**Project file.** `Topic.swift` was registered with object IDs that collided with other entries, which broke the iOS build. The IDs are now unique. Commit `afb7689` includes this fix.

**Verification.** The iOS build succeeds. `swift run StorageChecks` passes, including all 31 event catalogs. The topic list was checked in the simulator. The study screens were not checked there, because the simulator tool here cannot tap into them. Those screens need a manual check on a simulator or device.

### 2026-12-28 — Daily question rotation

Each new local study date gets five distinct questions. Three focus on the assigned lesson and review. Two draw from the full event catalog, with priority for reviewed workbook questions in Thermodynamics. HeatLab saves the set and its order on first open. It uses unseen questions first, then the least recently assigned. Version 5 preserves existing three-question days, attempts and scores.

The bundled Thermodynamics catalog now includes 171 reviewed workbook questions, bringing it to 372 questions and the offline total to 1,488 across 32 topics. A 30-day check assigned 150 unique questions, including 126 workbook questions. Storage checks passed for upgrades from versions 1, 2 and 4 and all 31 additional event catalogs. The schema and catalog checks passed. The iOS simulator build succeeded. The simulator service was unavailable for a live walkthrough.

### 2026-12-28 — Question bank and practice system

**Source workbook.** On December 24, we copied [the expanded Excel question bank](question_bank_with_diagram_descriptions.xlsx) unchanged into the repository in commit `450cf25`. It contains 2,245 question rows across 84 tests and 12 diagram descriptions. The workbook marks 123 rows as reviewed, 12 for review, 225 with parsed keys to check and 1,885 still needing keys. The app reads bundled JSON catalogs. Editing the spreadsheet alone does not change the questions students see.

**Thermodynamics.** The earlier reconciliation covered 135 transcribed rows. Repeated Belleville questions share entries, and drawing and short-answer tasks became multiple-choice problems with text descriptions where needed. The [Thermodynamics catalog](Source/Storage/catalog.json) contains 201 questions, including 165 adapted from or inspired by competition material and 36 HeatLab originals. Existing learners keep their progress in `study.sqlite`.

**Other events.** Commit `9d37722` added [31 event catalogs](Source/Storage/topics), each with four lessons, 12 flashcards and 36 HeatLab questions. These add 1,116 questions, bringing the offline total to **1,317 across 32 topics**. Commit `afb7689` connected those catalogs to the full study program. Divisions B and C share a catalog for the same event. Each event stores its own assignments, answers, review schedule and progress in a separate SQLite file.

**Practice and scoring.** Each new study day has five questions. Finishing the lesson and submitting each first answer count toward six daily tasks. Retries leave first-attempt accuracy intact. Misses appear in the mistake notebook and schedule a related card for tomorrow. Students can also try two optional lesson questions when available. The weekly challenge draws from studied units first and expands to other units when needed to reach ten questions.

**Verification.** Storage checks passed for all 31 new catalogs, including daily sets, ten-question weekly challenges and separate progress. Catalog validation, two schema tests and ten gateway tests passed. The catalog checks verify structure and answer indices. Scientific accuracy and alignment with event rules still need human review.

### 2026-12-30 — Daily questions use the random test method

Daily practice now draws its five questions the way Random test does: from the whole event bank, unseen questions first, then the least recently assigned, in random order. The set is still saved for the local date. This replaces the 2026-12-28 slot rules (lesson, weak and recent concepts, and the workbook quota) for daily practice. The lesson rotation and the cloud request format are unchanged.

**Consolidation.** The Random test commits and the daily change from the separate gptdev checkout now live in this repository. The uncommitted daily change was applied here. The README introduction, [CONTEXT.md](CONTEXT.md) and [docs/PLAN.md](docs/PLAN.md) were updated to match. The gptdev checkout and the HeatLab build caches and logs outside the project were removed. Its six chat logs were copied into this folder.

**Verification.** `swift run StorageChecks` passes, including the 30-day no-repeat rotation, the upgrade checks and the cloud request checks. `python3 docs/test_schema.py` and the gateway tests pass. The iOS app target was not built or run on a simulator or device.

### 2026-12-29 — Random tests

Students can open **Random test** from Today or Practice, choose a length, and draw questions from the current event without repeats. They can revisit answers and jump to skipped questions before submitting. Results show the score, each answer, and its explanation. Closing the test clears the session. Random tests score independently of daily practice and weekly challenges.

**Verification.** Storage checks passed for test length limits, unique questions, answer changes, incomplete submissions, scoring, and locking answers after submission. Both schema tests passed. The app compiled and linked against the iOS Simulator SDK. CoreSimulator refused the connection, so the screens still need a hands-on walkthrough.

### 2026-12-29 — HeatLab title page

HeatLab opens with a glowing atom above a two-tone title that pairs condensed **HEAT** lettering with an italic amber *Lab*. The subtitle uses spaced monospaced capitals. Tap **Explore topics** to open the SciOly topic list or use the back button there to return to the title page. Practice reminders skip the title page.

**Verification.** The app compiled and linked against the iOS Simulator SDK. Storage checks and both schema tests passed. CoreSimulator refused the connection, so the small-screen layout, back navigation and reminder flow still need a walkthrough on an iPhone or simulator.

### 2026-12-29 — More topic colors

Students can now choose from 32 colors, up from eight, on each event’s **Quick check** page or **Progress** tab. The picker groups similar shades together and uses a black checkmark in dark mode and a white one in light mode. Existing choices and default colors carry over.

**Verification.** All 32 topics kept their original defaults. A Swift check saved a different color for each topic and reloaded all 32 choices successfully. The app compiled and linked against the iOS Simulator SDK. Storage checks and both schema tests passed. CoreSimulator refused the connection, so the picker still needs a visual check in light and dark mode.

### 2026-12-30 — Learner profile

The learner can create an optional profile with a name of 1 to 30 characters and a grade from 4 to 12, defaulting to 6. The title page shows **Create profile** until one exists, then greets the learner by name and grade with an **Edit profile** button. The profile is stored in `UserDefaults` under `HeatLab.profile`, like the other device settings, so no SQLite migration was needed and existing progress is unchanged. Stored data that fails validation loads as no profile. Scope and acceptance criteria are in [PROFILE_SCOPE.md](docs/PROFILE_SCOPE.md). Code: [LearnerProfile.swift](Source/Storage/LearnerProfile.swift) and [ProfileEditor.swift](Source/App/ProfileEditor.swift).

**Verification.** `swift run StorageChecks` passed, including the new profile checks for trimming, name and grade limits, edit persistence and invalid stored data. `python3 docs/test_schema.py` passed, and `git diff --check` was clean. The iOS app built for the Simulator. After launch, the title page showed the Create profile button. Creating, editing and cancelling the profile form were not exercised interactively in this session.

### 2026-12-30 — Topic navigation and color menu

Tapping a topic opens its study program at once. The quick check, with the question, lesson, answer reveal and official resources, is the first card on Today. The topic color is a drop-down **Color** menu in the study toolbar, and on Progress it is a drop-down showing the current color. The separate quick-check page and the grid picker are removed. The choice is still saved on the device.

**Verification.** The iOS app typechecks against the iOS Simulator SDK. `swift run StorageChecks` passed, `python3 docs/test_schema.py` passed, and `git diff --check` was clean. The menu and the new topic tap flow were not checked interactively in the Simulator, so they need a visual check in light and dark mode.

Co-Authored-By: Claude Haiku 5.5 <noreply@anthropic.com>

### 2026-12-30 — Test pages for each topic

The Practice tab lists three tests for each topic: **Daily test**, **Random test** and **Weekly test**. Each opens on its own page instead of sharing the Practice tab. Random test is now a pushed page rather than a full-screen cover, and an unfinished test can only be closed through **Close**, which asks before discarding answers. Today's Random test, Weekly test and Extra practice buttons open the matching page. Reminders still open the Daily test.

**Verification.** The iOS app typechecks against the iOS Simulator SDK. `swift run StorageChecks` passed, and `git diff --check` was clean for the changed Swift file. The three pages, the back navigation and the discard prompt were not checked in the Simulator, so they need a manual walkthrough on a simulator or device.

Co-Authored-By: Claude Haiku 5.5 <noreply@anthropic.com>

### 2026-12-30 — Topic color previews

Open **Color** in the study toolbar or **Topic color** on Progress to preview all 32 colors. Each name has a colored dot beside it. A checkmark inside the dot identifies the current choice.

**Verification.** On an iPhone 17e simulator, selecting a new color changed the page tint and moved the checkmark in both menus. Screenshots showed light mode even after switching the simulator to dark mode, so dark-mode previews still need a visual check. The simulator build, storage checks, schema tests, topic checks and `git diff --check` passed.

### 2026-12-30 — Learner profile roadmap

The roadmap moved here from `docs/PROFILE_ROADMAP.md`. The scope is in [PROFILE_SCOPE.md](docs/PROFILE_SCOPE.md).

Status as of 2026-12-31. Phases 0, 1 and 2 are built: an optional name (1–30 characters) and grade (4–12, default 6), shown as a greeting on the title page and editable there. See [PROFILE_SCOPE.md](docs/PROFILE_SCOPE.md).

**Principles**

1. **Profiles stay on the device.** Several profiles can share a device, each with its own progress. Nothing syncs until a sync decision is made. No accounts yet.
2. **Collect the minimum.** The learner is a child. Do not add birthdays, photos, contact details, or school identifiers without a privacy review.
3. **Keep the name local.** The name is never sent to the cloud gateway or the OpenAI API. It appears only in on-screen text, and shared text only when the learner chooses to share it.
4. **Keep progress safe.** Profile details live in each profile’s `profile.json`, and division and My topics live in `UserDefaults` under the profile ID. Any change to per-event stores needs a numbered migration and an upgrade check, as AGENTS.md requires.
5. **Offline first.** Every profile feature works without the network.

**Phase 1 — Show who is studying (done 2026-12-30)**

Goal: the learner sees their name and profile in everyday screens, not only on the title page.

| Feature | Where | Notes |
|---|---|---|
| Personal greeting | Today, top of the screen | "Good morning, Maya." Uses the time of day. Falls back to no greeting if there is no profile. |
| Name on Progress | Progress header | "Maya's progress for Thermodynamics." |
| Edit from anywhere | Today and Progress toolbars | Reuses `ProfileEditor`. The title page remains the first-run entry point. |
| Avatar | Title page, Today | One of a fixed set of SF Symbols or emoji, tinted with one of the 32 topic swatches. No photo upload. Saved as one string. |
| Profile check | `StorageChecks` | Avatar IDs must come from the fixed set. Unknown values load as the default. |

**Done when:** the name appears on Today and Progress, editing updates both at once, and the existing profile checks still pass.

**Phase 2 — Competition profile (done 2026-12-31)**

Goal: the profile reflects the learner's competition goals, so Today reflects them too.

| Feature | Stored as | Why |
|---|---|---|
| Division (B or C) | Move `HeatLab.division` into the profile | One place for the learner's setup. Division still defaults to B. |
| Favorite events | List of event names, up to 5 | Pinned to the top of **My topics** and shown on Today. |
| Daily study goal | Minutes, 10 to 60 in steps of 5 | Matches the 20-minute sample session in CONTEXT.md. Today shows progress toward it, based on completed steps rather than time spent. |
| Competition date (optional) | A date | Today shows a countdown, for example "41 days until your competition." |
| Team name (optional) | Free text, 30 characters | Shown only in the profile. Not in notifications or shared text. |

**Decisions needed:**
- Should the study goal count completed tasks or time spent? Time needs an active-session timer, which adds complexity. This roadmap assumes tasks.
- Does the team name belong in the profile at all? It is optional and can be left out.

**Done when:** division and favorites reflect in Topics and Today, the goal and countdown show on Today, and no existing progress is touched.

**Phase 3 — Personalization**

Goal: the profile changes what the learner studies, and the app says the name in reminders.

| Feature | Dependency | Notes |
|---|---|---|
| Grade-aware content | Gateway change | Send the grade only, never the name, in the generation request. Lessons and questions adjust reading level. Requires updating `server/main.py` and its tests. |
| Self-rated confidence per event | A new table or a profile field | The learner rates each event 1 to 3 at setup. Confidence sets the starting difficulty for adaptive practice, and performance data takes over after a few answers. |
| Name in reminders | `Reminders.swift` | "Maya, your daily lesson is ready." Off by default, because lock-screen notifications can be seen by others. |
| Name on results | Random test and weekly results | "Maya scored 8 of 10." Shown on screen only. |

**Decisions needed:**
- Is the name in reminders on by default or opt-in? This roadmap assumes opt-in.
- Should confidence ratings be editable at any time, or only at setup?

**Risks:** Grade-aware content changes what the cloud generates. Check accuracy and reading level for each grade before release, as AGENTS.md requires for curriculum changes.

**Done when:** the gateway request has no name, the reminder setting defaults to off, and generated content is checked against the grade range.

**Phase 4 — Multiple profiles on one device (done 2026-12-31)**

Goal: a family or a team can share a device, with separate progress for each learner.

- Each profile gets its own folder of event stores, for example `Application Support/HeatLab/<profile-id>/`.
- Existing installs migrate to a "default" profile that keeps the current files in place, so nothing moves for current learners.
- A profile picker appears on the title page. Switching profiles locks the app and reloads the study state.
- Reset and app lock apply only to the active profile.

**Decision needed:** whether each profile gets its own app lock setting. This roadmap assumes yes, because a sibling might need to be locked out of another's progress.

**Risk:** this is the largest change in the roadmap. It touches the storage paths, the migrations, the reminder scheduling, and the lock state. It should not start until Phases 1 and 2 are in use.

**Phase 5 — Sync and family features (deferred)**

Cross-device sync, a parent view, and parental controls need accounts, a server, and a privacy review for a child's data. Do not start until the learner is using the app on a device they might replace, and the family has said they want it. Confirm the questions in PLAN.md first: whether progress must survive device replacement, and the family's oldest supported iPhone version.

**Summary**

| Phase | Adds | Depends on | Size |
|---|---|---|---|
| 0 (done) | Name, grade, title-page greeting | — | Small |
| 1 | Greeting on Today, name on Progress, avatar, edit anywhere | Phase 0 | Small |
| 2 | Division, favorites, study goal, competition countdown, team name | Phase 1 | Medium |
| 3 | Grade-aware content, confidence ratings, name in reminders and results | Phase 2, gateway change | Medium–large |
| 4 | Multiple profiles on one device | Phases 1–2 in use | Large |
| 5 | Sync, accounts, parent view | Privacy review, server | Large, deferred |

**Open questions for the family**

1. Should the study goal count tasks completed or minutes spent?
2. Should the name appear in reminder notifications, and is it on by default?
3. Will more than one child use the same device? That decides whether Phase 4 is needed soon.
4. Is a team name useful, or should it be left out?

### 2026-12-30 — Profile phase 1: greeting, avatar and edit everywhere

Phase 1 of the profile roadmap is built.

- **Avatar.** The learner picks one of eight symbols: atom, flask, leaf, bolt, globe, sun, moon or star. The title page shows it in amber. Today shows it in the topic's color. Profiles saved before avatars load with the atom.
- **Greeting on Today.** Today opens with "Good morning, Maya." (morning before noon, afternoon before 5 p.m., evening after), the avatar and the grade.
- **Name on Progress.** Progress opens with "Progress for Maya". The heading avoids a possessive, which reads awkwardly for names ending in s.
- **Edit from anywhere.** A profile button on the Today and Progress toolbars opens the same editor as the title page. Saving updates the greeting and the heading at once.

**Choices.** The avatar uses the amber title color on the title page and the topic color on study screens, so it is not stored per topic. The avatar is a fixed symbol set, not a photo, so no permission is needed. The name is still not sent to the cloud, and it appears only in on-screen text.

**Verification.** `swift run StorageChecks` passed with new checks for avatar round-trip, the default avatar for older profiles, unknown avatars falling back to the default, and the greeting at each time of day. `python3 docs/test_schema.py` passed, and `git diff --check` was clean. The iOS app built for the Simulator. A seeded profile showed the avatar and greeting on the title page after reinstalling the build. Creating and editing the profile through the sheet, and the Today and Progress headings, were not exercised by tapping because the Simulator cannot be driven from the command line here.

### 2026-12-31 — Profile phase 2: competition profile

Phase 2 of the profile roadmap is built.

- **Division** moved into the profile. Topics still remembers the division you browse, and saving the profile sets it to the profile's division.
- **Competition day** is optional. Today shows "N days until your competition", "Competition is today." on the day, and nothing after it.
- **Daily goal** is 10 to 60 minutes in steps of 5, defaulting to 20. The app can't time sessions, so Today shows the goal beside the tasks done (for example "Daily goal 20 minutes · 3 of 6 tasks done"). Progress counts finished tasks, as the roadmap decided.
- **Favorites** are up to five events. They appear first in My topics, and saving adds them to My topics if they weren't already there.
- **Team name** is optional, up to 30 characters, and appears only in the profile editor. It is not in notifications or shared text.

**Decisions.** The goal is a target, not a timer. Favorites are added to My topics rather than becoming a separate list, so My topics stays the one place that lists study events. Profiles saved before phase 2 load with the defaults: division B, a 20-minute goal, no date, no team and no favorites.

**Verification.** `swift run StorageChecks` passed, including the new checks for older profiles loading with defaults, division, goal, team name and favorite limits, duplicate favorites, the countdown on the day, before and after it, and an out-of-step goal loading as no profile. `python3 docs/test_schema.py` passed, and `git diff --check` was clean. The iOS app built for the Simulator. The Today and Topics screens and the editor's new sections were not checked on a simulator, because the Simulator can't be driven past the title page from the command line here.

### 2026-12-31 — Multiple profiles and gateway daily cap

Merged the `title-profiles-cloud` and `cloud-ai-gateway` branches into main. Each profile has its own folder with `profile.json` and one SQLite file per event, plus its own division and My topics. The title page offers Explore topics, Choose, Switch, Create and Edit profile. Deleting a profile requires device authentication. An install from before profiles moves its progress, saved profile and settings into a "Main profile" on first launch.

The gateway keeps the multi-question generation and free.ai provider from main and adds the daily cap (`GATEWAY_DAILY_LIMIT`, default 20), a `/healthz` probe, `Cache-Control: no-store`, and stricter request checks. The Render blueprint is in `render.yaml`.

**Verification.** `swift run StorageChecks` passed, including new checks for profile creation, sign-in isolation, lock resume, deletion, and migration of an existing install. The gateway tests (12) and `docs/test_schema.py` passed. The iOS app builds for the simulator and launches on a fresh install; the title page was checked by screenshot. Create, switch, lock and delete were not exercised through the UI.

### 2026-12-31 — Profile switching roadmap

Switching profiles took a trip to the Progress tab, and the picker showed only names. The roadmap for making switching quicker:

**Phase A — Quick switch from study screens (done 2026-12-31).** The profile button on every study tab is a menu. It has Edit profile, the other profiles under **Switch to**, and **Manage profiles**. Switching keeps the open event, and the study view reloads for the new profile, so an app lock on that profile is asked for at once.

**Phase B — Richer picker (done 2026-12-31).** Each row shows the avatar, grade and division, and the signed-in profile is marked **Signed in** with a checkmark. Profiles sort by most recent sign-in, the five most recent are remembered in `HeatLab.recentLearners`, and deleting a profile forgets it.

**Phase C — Return to the last event (planned).** Explore topics opens the event the profile studied last, not the Topics list. Store the last event per profile in its folder. Switching profiles then lands on that profile's own event.

**Phase D — Skip the picker for one profile (planned).** With one profile, Explore topics signs straight in and the title page hides Choose profile. Create another profile from Progress or the profile menu.

**Decisions.** Switching does not ask for device authentication, because no progress is removed. Deleting still does. The most recent list holds five profiles, which covers a family or a team sharing one device.

**Verification.** `swift run StorageChecks` passed with new checks for recent-profile ordering, the five-profile limit and forgetting a deleted profile. `git diff --check` was clean and the iOS app built for the Simulator. Seeded profiles loaded on launch, and the title page showed Choose profile. Tapping into the profile menu and the picker was not exercised, because the Simulator can't be driven past the title page from the command line here.

### 2026-12-31 — Event artwork and visual refresh

Each of the 32 events has its own artwork: an SF Symbol on a gradient in the topic's color. The topic list, My topics and the picker show the artwork, and each event’s Today page opens with a banner showing its symbol, name and division. The app uses the rounded system font, except the HEAT wordmark and notes text follow the same rounded design. Symbols were chosen from the system set, so no image assets were added and no photos are used.

**Verification.** The iOS app builds for the simulator and `swift run StorageChecks` passes. Screens were not reviewed in the simulator after this change.

### 2026-12-31 — Rounded text across the app

Text used the default system font, which looked plain. Body text across the app now uses SF Rounded. The app root sets `fontDesign(.rounded)`, so SwiftUI text follows it, and the notes editor uses the rounded body font too. The wordmark keeps its condensed heavy "HEAT" and serif italic "Lab", and the monospaced subtitle is unchanged.

**Verification.** The iOS app built for the Simulator, and the title page was captured after the change. The rounded design applies to SwiftUI text. The wordmark was checked after it briefly picked up the rounded design by mistake. Study screens, the notes editor and the change in body text were not checked in the Simulator, because it can't be driven past the title page from the command line here.

### 2026-12-31 — Keyed competition questions for Remote Sensing and Anatomy and Physiology

The Google Drive test folders were downloaded to `~/Downloads`: UChicago 2025 Division C tests with keys, USC 2026 Division C tests and keys, RSOI 2026 and MVSO 2025 folders, and a Division B folder. Most Division B files are tests without keys. Many Division C tests mark the correct answer only visually, and many questions depend on an image, so only questions that are self-contained and keyed in text were used.

Remote Sensing gained 22 questions from the 2025 UChicago Invitational test and key. Anatomy and Physiology gained 11 from the 2026 USC Invitational Division C test and key. Each question keeps the official key's answer and has a short explanation written for this app. The catalogs now have 158 Remote Sensing questions and 47 Anatomy and Physiology questions.

Not used: a Remote Sensing question about the South Pole ozone hole was left out because the keyed answer (late summer) does not match the usual September to October peak. Other keyed questions were left out because the correct answer was disputed or depended on a date that may change.

Still open: most other events have keyed tests in these folders, but their answer letters are not in the extracted text, or their questions need images. Those events still have 36 questions each.

**Verification.** `swift run StorageChecks` passed on the committed tree with the new JSON, and `docs/test_schema.py` passed. A count harness loaded the catalogs through the storage layer: Remote Sensing shows 158 and Anatomy and Physiology shows 47, and the other events are unchanged. The iPhone app was not rebuilt or reviewed in the Simulator, because the Simulator was not run for this change.

### 2026-12-31 — Downloaded competition test audit

The five local folders contained 240 files, including tests, keys, answer sheets and supporting material. The audit excluded Finder metadata.

| Folder in Downloads | Files |
| --- | ---: |
| Division B website tests | 22 |
| `Division C` (MVSO) | 39 |
| `Division C-2` (RSOI) | 47 |
| `Division C-3` (USC) | 57 |
| `Division C-4` (UChicago) | 75 |

All 170 PDFs opened and rendered at thumbnail size across 2,166 pages. CoreGraphics issued a PDF warning during rendering. All 64 Word files and both PowerPoint files passed ZIP integrity and XML parsing checks. The remaining files were three images and one text note. A scan of PDF tests and station packets found 57 files with consecutive numbered labels starting at 1. Some tests restart numbering by station or use images. OCR failed on the USC Designer Genes test because Vision could not create a pixel buffer. The original Drive inventories were unavailable for comparison, so completeness across all five downloads remains unverified.

**Question coverage in the two tests used for the last import**

| Division C test | Questions present in both test and key | In HeatLab | Outside HeatLab |
| --- | --- | ---: | ---: |
| UChicago Remote Sensing | 40 multiple-choice and 6 free-response | 22 | 18 multiple-choice and 6 free-response |
| USC Anatomy and Physiology | 75 multiple-choice | 11 | 64 multiple-choice |

All 33 imported question IDs were unique and their correct answer positions matched the local keys. The other 88 questions are present in the downloads. The USC Anatomy test cover says 2025 and its key says 2026. HeatLab uses the key’s year.

**Repository checks.** The schema checks passed. The topic validator flagged all 33 imported source labels, 12 questions with three or five choices, and the fifth answer position in Anatomy and Physiology. The validator expects HeatLab attribution, exactly four choices and four distinct correct answer positions.

### 2026-12-31 — Cloud AI: free.ai provider

The gateway called free.ai at `/v1/chat/completions` with the model `auto`. Neither is documented by free.ai, so those requests were likely failing. Requests now go to `POST https://api.free.ai/v1/chat/` with the model in `FREE_AI_MODEL`, which defaults to `qwen7b`, a model id named in free.ai's docs. Free.ai has no documented JSON mode, so the gateway reads the JSON object from the reply even when it is wrapped in code fences or prose. The content checks for lessons and questions are unchanged. The plan is in [CLOUD_AI_PLAN.md](docs/CLOUD_AI_PLAN.md).

**Verification.** Gateway tests (15) pass, including the new endpoint, model, and reply-parsing cases. `swift run StorageChecks` and `docs/test_schema.py` pass. No live call was made, because no free.ai key was available here. Still unverified: the `qwen7b` id on a real account, whether free.ai's `/v1/models` exists for `/health`, and the quality of free.ai output.

### 2026-12-31 — Random tests by question source

Commit `5555bc5` adds **Real SciOly questions** and **AI-generated questions** to Today and Practice. The competition bank includes sourced adaptations and shows attribution during review. It excludes original questions inspired by past tests. The AI bank uses saved Cloud AI questions and can request three more at a time for the current session. Bundled questions labeled only HeatLab have no verified AI attribution.

**Verified.** Storage checks across 32 events, both schema tests, 15 simulated gateway tests and the iOS Simulator build passed. HeatLab launched on the iPhone 17e simulator. The screen walkthrough and live AI request are pending.

**Resume here.** Open Thermodynamics from Today and Practice. Start a Real SciOly test, change an answer, submit and expand a result to check its source. Check an event without past questions. Try saved AI questions offline, then generate a batch with a configured gateway. Check retry after a connection failure and confirm that closing the test clears the batch and preserves daily progress.

### 2027-01-01 — Real SciOly questions from the workbook

The Thermodynamics **Real SciOly questions** bank had 304 questions, while the workbook had 360 rows with answer keys. Of those, 171 were already bundled and 109 were new, so the bank now has 413. The new questions come from rows marked Reviewed or Key parsed - check, with multiple-choice, true/false or practice-choice short answers. They keep the workbook's option order and key, and use the prefix `wb-` with the workbook's question ID. Duplicate prompts and 12 rows marked Review were left out.

The bundled catalog now has 481 questions, including 280 workbook questions. New questions are spread across the existing thermodynamics units by keyword. The workbook has no explanations, so each new explanation states the workbook key and points to the source test. Those explanations need a later review before they are used as teaching material.

Other events still show **No past tests available for this event yet**. The workbook has 16,161 rows, but 15,801 have no answer key. The keyed rows are thermodynamics tests. Events without keyed workbook questions cannot show real past questions until their keys are added.

**Verified.** `swift run StorageChecks` passes, including the updated counts of 413 competition and 481 total questions. `docs/test_schema.py` passes. `git diff --check` reports no whitespace errors. The app was not run on a simulator or device in this change.

**Open.** `Source/Storage/topics/heredity.json` had uncommitted edits made outside this change, so it is not included in this commit.

### 2027-01-01 — AI-generated questions for each event

Every event catalog now bundles about 100 AI-generated multiple-choice questions, 3,226 in total across 32 events (95 to 104 per event). They are stored in each catalog as `ai-bank-<event>-NNN` with source `Cloud AI`, so the **AI-generated questions** random-test bank draws from them without a connection. Daily practice, extra practice and weekly tests still use only the event's other questions, so the daily flow is unchanged.

Resetting progress keeps these bundled questions. Earlier saved Cloud AI questions (`ai-` IDs without the `ai-bank-` prefix) are still removed on reset, as before. `docs/test_topics.py` now accepts the `Cloud AI` source for `ai-bank-` questions and requires 95 to 105 of them per event. `Tests/StorageChecks.swift` and `Tests/TopicChecks.swift` were updated for the new Thermodynamics counts (585 problems in the catalog, 104 AI questions).

**Verified.** `swift run StorageChecks` passes. `docs/test_schema.py` passes. `git diff --check` reports no whitespace errors. Existing catalog questions, units and cards are unchanged; the diff only adds AI-generated questions and the array closings they require.

**Open.** `docs/test_topics.py` still fails for `anatomy-and-physiology.json` and `remote-sensing.json`. Those files already failed at the previous commit because of keyed past-test questions that have three choices or a source label other than `HeatLab`. They are not part of this change and need a separate fix. The app was not run on a simulator or device in this change.

### 2027-01-01 — Rewards for completing a lesson: roadmap

Students finish a unit by tapping **Finish lesson and review** on Learn. Today the only feedback is a checkmark in the curriculum map and a count on Progress. This roadmap adds visible rewards for that step. Rewards celebrate effort and never change scoring: first-attempt accuracy, retries, spaced repetition and daily assignments stay as they are, and resetting an event's progress clears its rewards.

**Principles.** A reward is granted once per unit, on the first completion, and is never revoked. Rewards are stored with the unit's stable ID, so they survive relaunches and app updates. Rewards stay local to the profile and are not sent to the AI tutor. Every reward has text and does not rely on color or animation alone, and it respects Reduce Motion.

**Phase 1 — Completion panel (no storage change).** When the current unit is complete, Learn shows a reward panel with the unit title, the number of units finished, and the next unit to study. Today shows the same message after the lesson is finished. The panel is derived from the existing `lesson_completion` table, so no migration is needed. *Acceptance:* finishing a lesson shows the panel once; relaunching still shows it while the unit is the current one; retries and flashcards do not change it.

**Phase 2 — Reward ledger (schema migration 7).** Add a `reward` table keyed by `(profile, unit_id, kind)` with an `earned_at` timestamp. `finish` inserts the unit-completion reward with `INSERT OR IGNORE`, in the same transaction as `lesson_completion`. Migrate from version 6 without changing existing completions, and backfill a reward for each completed unit. *Acceptance:* upgrade from version 6 keeps every completed unit and adds one reward for each; a repeated finish adds nothing; reset removes rewards with progress.

**Phase 3 — Milestone badges.** Award badges for 1, 3, 6 and 11 finished units, and for finishing lessons on three consecutive local calendar days. Show earned badges on Progress with the date earned and the next badge to reach. Badge rules live in the storage layer and are covered by `StorageChecks`. *Acceptance:* a badge appears once, at the exact threshold, and uses the device's local date for streaks.

**Phase 4 — Celebration and accessibility.** Add a short, non-blocking celebration on the first completion of each unit. It must be skipped when Reduce Motion is on, must be readable by VoiceOver as a single announcement, and must work at large text sizes. *Acceptance:* the message is announced once, nothing blocks the next action, and the layout holds at accessibility text sizes.

**Out of scope for now.** Points, coins, shops, leaderboards, and rewards tied to daily-goal minutes or to correct answers. These would change how learning is scored, so they need a separate decision.

**Phase 1 done.** Learn shows a **Unit complete** panel while the current unit is finished. It names the unit, gives the count of finished units and the next unit, or says all units are finished. Today shows **Unit reward earned** under the tiles. The panel reads from `lesson_completion`, so there is no migration, and it does not affect scoring. `Source/App/HeatLabApp.swift` builds for iPhone Simulator (iPhone 18 Pro) with `xcodebuild`. `swift run StorageChecks` and `docs/test_schema.py` pass. Not yet checked: the panel on a simulator screen and at accessibility text sizes. Phase 2 (reward ledger and migration 7) is next.

### 2027-01-01 — Daily and weekly rotation countdowns

Daily questions already change every local calendar day, and the weekly test already changes every ISO week (Monday to Sunday). This change shows the student when each change happens. Today shows **Today’s questions change in** with a live countdown to the next local midnight. The weekly challenge on Today and the weekly test page show **This week’s test closes in** while a test is open, **New weekly test in** before one is started, and **Next weekly test in** after submission. The countdown shows `HH:MM:SS`, with days first when more than a day remains. When it reaches zero, the app reloads the study plan.

An unsubmitted weekly test is not scored when the week ends, and the page says so. Daily questions that are not answered by midnight are replaced, as before.

**Code.** `RotationSchedule` in `Source/Storage/Pilot.swift` computes the next local midnight and the next ISO Monday. `Study` carries `nextDailyChange` and `nextWeeklyChange`, set on every load. `countdownText` formats the time left. `RotationCountdown` in `Source/App/HeatLabApp.swift` is a one-second `TimelineView` that reloads through `send(.load)`. No schema change was needed.

**Verified.** `swift run StorageChecks` passes, including `checkRotationSchedule` (boundaries across a Friday and a Sunday, the Monday boundary, formatting, and the stored snapshot). `xcodebuild` builds HeatLab for the iOS Simulator. The app launched on the simulator title page. The Today and test-page countdowns were not viewed on screen, because they need a profile and topic first.

### 2027-01-02 — Rewards phases 2 to 4: ledger, badges and celebration

**Ledger (migration 7).** Schema version 7 adds a `reward` table with a stable `id`, a `kind` (`unit`, `milestone` or `streak`), the `unit_id` for unit rewards and the time earned. `finish` grants the unit reward only on the first completion of a unit, in the same transaction as `lesson_completion`. Existing completions are backfilled as unit rewards, and milestones for the earlier completions are backfilled by order. Streaks are not backfilled; they are checked on the next completion. Reset deletes rewards with progress. Profiles already have separate databases, so rewards are per profile without a profile column.

**Milestones and streak.** Milestones are granted at 1, 3, 6 and 11 finished units, once each. The streak is granted when lessons were finished on three consecutive local calendar days, using the same `date(…, 'localtime')` as daily progress. Events with fewer units, such as the four-unit event catalogs, cannot reach 6 or 11 units, so those badges stay locked there.

**Progress.** A **Rewards** panel lists each unit reward with its date, then shows the milestone and three-day badges as earned or locked. Locked badges are labelled as locked for VoiceOver.

**Celebration.** Completing a lesson shows a **Reward earned** banner on Learn, naming each reward from that completion. It stays until the next action refreshes the snapshot, and it is never shown from the stored data on later loads. VoiceOver announces it once through `AccessibilityNotification`. Reduce Motion removes the fade.

**Not changed.** Scoring, first-attempt accuracy, daily assignments and spaced repetition are unchanged. Rewards only add records and display.

**Verified.** `swift run StorageChecks` passes, including the new `checkRewards` (first completion, repeated finish, day two and day three with streak, reopen, a gap that does not extend the streak, and reset) and the version 5 upgrade, which now also creates the reward table. The newer-schema check now expects version 8. `xcodebuild` builds HeatLab for the iOS Simulator.

**Not yet checked.** The banner, ledger and badges were not viewed on a simulator screen, and not at accessibility text sizes. Unit and milestone rewards are not yet shown on Today beyond the existing line.

**Note.** `Tests/` contains untracked PDF folders that are not part of this change, and SwiftPM prints a warning that it found unhandled files there. They are not committed here.

### 2027-01-01 — Notes: Google Docs features roadmap

Event notes already support bold, italic, underline, search, autosave and deletion. This roadmap adds the Google Docs features that help a student organize study notes. It leaves out features that need accounts or a different editing model, because notes stay on the device.

**Principles.** Notes keep working offline and stay on the device. Formatting is stored as structure (a block kind per paragraph and style flags per run), not as markup, so search and text sharing still work on the plain text. Existing notes need no database migration: new fields are stored in each note's JSON document, and notes saved before this change load with defaults.

**Phase 0 — Visible text.** Note titles and previews in the list stop at two lines, and the editor title cannot wrap, so long text is cut off. The list shows full titles and previews, and the editor title wraps. *Acceptance:* a long title and a ten-line note are fully visible in the list and editor at large text sizes.

**Phase 1 — Paragraph formatting.** A **Text style** menu offers Normal text, Heading and Subheading. Bulleted and numbered lists are added, and strikethrough joins bold, italic and underline. Return on an empty list item ends the list. The toolbar scrolls sideways so every control fits on a small screen. *Acceptance:* each style survives relaunch and editing; headings and lists are preserved when text is edited around them; undo and redo cover formatting changes; numbered items continue across a list.

**Phase 2 — Note management.** A note can be duplicated from the list, by swiping or with a long press. The copy is titled "Copy of …" and keeps its text and formatting. Each row shows the note's word count. *Acceptance:* a duplicate is a separate note, and editing one leaves the other unchanged; the word count updates as the note changes.

**Out of scope for now.** Real-time collaboration, comments and suggestions, tables, images, links, equations, page layout and Google Drive sync. Each needs accounts, a different editing model or a separate decision about where notes are stored.

### 2027-01-01 — Notes roadmap: completed

All three phases of the [Google Docs features roadmap](#2027-01-01--notes-google-docs-features-roadmap) are built. Deletion was already on `main` (commit `8a5f86a`): the editor has **Delete note** with a confirmation, and the list supports swipe and long-press deletion. It was checked in the code, not on a screen.

**Phase 0 — Visible text.** The list no longer limits titles or previews to two lines. The editor title is a wrapping field of up to four lines. A line break in the title moves the cursor to the body.

**Phase 1 — Paragraph formatting.** The **Text style** menu offers Normal text, Heading and Subheading. **Bulleted list** and **Numbered list** toggle list items, and numbers continue across a list. **Strikethrough** joins bold, italic and underline. Pressing Return on an empty list item ends the list. The toolbar scrolls sideways so every control fits on a small screen.

**Storage.** `StudyNote` gains `blocks`, one per formatted paragraph, and a `strike` flag on each style. Both are stored in the note's existing JSON document, so no database migration was needed. Notes saved earlier decode with no blocks and no strikethrough. `saveNote` rejects a block outside the text, as it already did for styles. `StudyNote.wordCount` counts words.

**Phase 2 — Note management.** **Duplicate** in the swipe actions and the long-press menu saves a copy titled “Copy of …” with the same text and formatting, and shows it first in the list. Each row shows its word count.

**Files.** `Source/Storage/StudyAPI.swift` (note model and validation), `Source/App/Notes.swift` (list, editor and formatting), `Tests/StorageChecks.swift` (new checks), `README.md`.

**Verified.** `swift run StorageChecks` passes. The new checks save a note with a heading, a bullet, a numbered item and strikethrough, reopen the database and compare the note. They check that a block outside the text is rejected, that a note saved without the new fields decodes with defaults, and that word counts ignore extra spaces. `docs/test_schema.py` passes. `xcodebuild` builds HeatLab for the iPhone 18 Pro simulator with no warnings from the edited files.

**Not yet checked.** The simulator tool here cannot tap, so the notes screens were not viewed or used. Still to check on a device or simulator: how bullet and number markers draw in the editor, how headings look beside body text, Return on an empty list item, long titles wrapping, and the toolbar's scrolling at large text sizes. Numbered lists rely on UIKit's list markers, which may need adjusting after a visual check.

### 2027-01-01 — Past-test questions for each event

The Tests folder, the Division B folder and the Hylas SO folder were read for multiple-choice questions. 892 PDFs were converted to text, and 72 Word files were read. Each question was matched to one of the 32 app events by folder and file name, and each test was paired with the answer key in its folder.

**What changed.** 470 questions with an official key answer now appear in 12 event catalogs under stable IDs `real-<event>-<hash>`. They are listed under **Real SciOly questions** in Random test. Daily questions and the weekly challenge draw from each catalog, so the new questions reach them too. Existing IDs, progress and scores are unchanged, and Thermodynamics is unchanged.

**Workbook.** [The question bank](question_bank_with_diagram_descriptions.xlsx) gains 2,241 question rows under test IDs R001 to R141, with 474 keyed rows, and 141 rows on the Summary sheet. Keyed rows are marked "Key from test key; needs review". The other 1,767 rows are marked "Needs key".

**Filtering.** An item was left out when it needs an image, figure, table or diagram, has fewer than three or more than five options, reads like instructions or a scoring line, or repeats another question in the same event. Free-response, cipher and build tasks are not multiple choice and are not included.

**Verification.** Answers were read from the key text only. Keys shown as images or highlights have no text, so their questions stay in the workbook without answers. A read-through of 14 sampled keyed questions showed no wrong answers, but that is a sample, not a review, and the keys have not been checked against the source pages. `docs/test_topics.py` now accepts three- to five-option past-test questions with a source label for `real-` IDs. The two older past-test rows already needed that, and the check failed at HEAD. `swift run StorageChecks` passed on a clean export of this commit, including the per-event counts and the 36-question default.

**Not covered.** Events without an app catalog, such as Entomology, Machines, Materials Science, Metric Mastery, Potions and Poisons and Ornithology, have tests in the folder but nowhere to show them. Twenty of the 32 app events, Thermodynamics among them, got no new questions from the folder. The PDFs and Word files remain untracked in `Tests/` and the Division folders.

### 2027-01-03 — Badges for each profile

**Badges.** There are 14 badges, each with a unique name and a short rule. They reward different habits:

- **Units:** First Unit (1), Rising Scholar (3), Halfway Hero (6), Unit Master (11).
- **Study time:** Early Bird (a lesson finished before 8:00 AM), Night Owl (a daily answer at 9:00 PM or later).
- **Streaks:** Three in a Row (lessons on three days in a row), Full Week (seven days in a row).
- **Accuracy:** Sharp Shooter (all five daily questions right on the first try), Mistake Mender (a missed question answered correctly on a retry), Perfect Ten (10 of 10 on a weekly test).
- **Practice:** Weekly Regular (three weekly tests submitted), Question Collector (50 first-attempt answers), Extra Mile (both extra practice questions finished in one day).

Each badge is granted once, in the event database that earned it, and is dated from that event. The rules are in `Source/Storage/Badges.swift` (catalog and reader) and `awardBadges` in `Source/Storage/Database.swift`. They are checked on every study action, in the same transaction.

**Migration 8.** Adds a `badge` table. Existing milestone and streak rewards are carried over as their badges, so nothing already earned is lost. Unit rewards stay in the `reward` table. Reset clears badges with progress.

**Artwork.** The 14 medallions are original drawings generated for this app, not downloaded images, so there are no licence questions. They are in `Source/App/Assets.xcassets` as `badge-<id>` image sets: a coloured medal per category with a white glyph. Locked badges are dimmed with a lock.

**Profile badges.** Tapping a profile in the profile list opens its badges, grouped by category, with each earned date or "Locked". The sheet reads the profile's event databases directly, so signing in is no longer needed to view them. A **Sign in** button in the sheet signs in as before. Deleting a profile still uses its trash button. When app lock is on, the device owner must unlock before the badges load, as for progress. `BadgeBook.earned(in:)` reads the files read-only and does not migrate or change them.

**Progress and Learn.** Progress shows the profile's badges and its unit rewards with dates. The Learn banner names any unit reward and any new badge, with its artwork, and is announced once.

**Limits.**
- Perfect Ten, Weekly Regular and Extra Mile have no stored times, so they are dated when first seen.
- Unit Master and Halfway Hero can only be earned in events with that many units. Thermodynamics has 11 units; the four-unit event catalogs cannot reach 6 or 11.
- Random tests are not stored, so they earn no badges.
- A profile's badges are the earliest date per badge across all its events.

**Verified.** `swift run StorageChecks` passes, including `checkRewards`. It covers an early-morning finish, a three-day run with Rising Scholar, a 10 PM answer set with Night Owl and Sharp Shooter, a retry with Mistake Mender, extra practice with Extra Mile, a full-marks weekly test with Perfect Ten, reopening, `BadgeBook` reading exactly the expected set, and reset. The version 5 upgrade creates the badge table. The newer-schema check now expects version 9. `xcodebuild` builds for the iOS Simulator.

**Not yet checked.** The profile badges sheet, the Progress grid and the Learn banner were not viewed on a simulator screen, and not at large text sizes. The artwork was checked only as a contact sheet.

### 2027-01-03 — Past-test folder recheck

The test folder was checked again for new or changed competition files. It holds 892 PDFs and 72 Word files, the same files that were read for the 2027-01-01 past-test update, and none was added or modified. The Division B, Division C, and Hylas folders now sit inside `Tests/`; that move does not change any question. The scoresheets, image sheets, slides and spreadsheets in the folder were not read, because they hold no new multiple-choice questions to add. The app bank and the question workbook are unchanged in this commit.

**Verification.** A file list and modification-time comparison against the earlier extraction found no new or changed PDFs or Word files. No app code or catalog changed, so no app checks were rerun.
