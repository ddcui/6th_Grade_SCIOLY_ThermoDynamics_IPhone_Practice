# HeatLab

Science Olympiad study for iPhone with an offline catalog and optional cloud AI generation. The bundled catalog includes 11 thermodynamics units, 26 flashcards and 372 multiple-choice problems, including 165 adapted from or inspired by sample competition tests and 171 reviewed questions from the local test workbook. Today links to Learn, Cards, Practice and Progress. Each day offers a rotating lesson, practice across current and previously studied concepts, and due flashcards. The app saves the lesson and three questions for that date. Progress counts first attempts by concept and lists missed questions with solutions.

## Choose a SciOly topic

The main screen lists all 23 national events in each 2027 division. Choose [Division B](https://www.soinc.org/events/2027-division-b-events) or [Division C](https://www.soinc.org/events/2027-division-c-events), then search or browse by category. Each event has an offline quick check and a link to official online resources. Thermodynamics opens the full study program. Use Topics from any study tab to return to the event list.

Each new local study date gets a different lesson from the previous assignment. Unfinished units come first, starting with the least recently assigned. The last unfinished unit alternates with review. After all units are complete, reviews rotate through the curriculum. Skipped dates create no assignments.

Today counts four tasks. Finish the lesson and submit an answer to each of the three daily questions. A first submission counts even when incorrect. Retries, browsing, flashcards and quick checks add no extra credit. The Progress tab tracks first-attempt accuracy and unique units finished across days.

## Check the interface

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

Package.swift builds the shared storage code and a command-line check. It uses a disposable database. The iPhone app keeps one database per profile at Application Support/HeatLab/learners/<profile-id>/study.sqlite inside its container, with the profile list in learners.json. A single actor serializes access. An install from before profiles has its study.sqlite moved into a profile named “Main profile” on first launch. On first launch the schema transaction creates version 1, then upgrades through versions 2 and 3 for saved daily lessons, personalized content and weekly tests. Existing progress and question IDs are preserved. Subsequent launches reject unknown versions. Add numbered upgrade migrations before changing the deployed schema.

## Local backend

The iPhone calls [StudyAPI](Source/Storage/StudyAPI.swift) directly. A device can hold several local profiles, and each profile has separate progress. There is no HTTP listener, remote account or sync. All study operations return a refreshed Study snapshot.

| API | Behavior |
|---|---|
| createLearner(named:) | Add a profile. Names are trimmed and must have 1 to 40 characters. |
| signIn(learner) | Open a profile and load today’s set. Authenticate first when app lock is on. |
| signOut() | End the session and return to the profile list. |
| deleteLearner(learner) | Require device authentication, then remove that profile and its progress. Signing out first if it is active. |
| start() | Resume the signed-in profile after unlock. Fails with signedOut if no profile is signed in. |
| perform(.load, day:) | Refresh the current local date, questions, due cards, notebook and scores. |
| perform(.finish, day:) | Record the first completion of the day’s assigned lesson. |
| perform(.rate(card, rating), day:) | Schedule an available card. Ratings 0, 1 and 2 mean Again, Hard and Got it. Again allows one extra review per session. |
| perform(.answer(problem, choice, attempt), day:) | Use stable string problem IDs, zero-based choice indices and one-based attempt numbers. Matching replays return saved progress. Conflicting replays and skipped attempts fail. |
| perform(.reset, day:) | Require device authentication, clear all learner history in one transaction and create a fresh daily set. Clear personalized generated content and weekly assessments, retain bundled content and app lock settings. |
| setAppLock(enabled) | Authenticate before changing the local lock preference. |
| lock() | Drop the open database and invalidate pending results. The signed-in profile stays selected so unlocking resumes it. |

Profiles are local. Signing in does not ask for device authentication unless app lock is on. Deleting a profile always does. There are no passwords or accounts, so a profile is not protected from someone who can already unlock the device.

Use the snapshot’s day for writes. On a stale date, reload before submitting again. Errors leave the UI free to retry. A failed transaction rolls back. A completed write can persist even if the session closes before the UI receives its result.

App lock is optional and off initially. Under Progress, enable it to require device authentication at launch and after backgrounding. Anyone who can authenticate as the device owner can unlock the app. Reset requires both the confirmation dialog and device authentication even when app lock is off. Devices without a configured authentication method cannot enable the lock or reset through the app.

StorageChecks uses isolated databases and simulated authentication outcomes. On an iPhone, verify enrollment and cancellation, background and relaunch behavior, passcode fallback and reset on disposable test data.

## Expand the study catalog

Edit [catalog.json](Source/Storage/catalog.json) to add concepts in curriculum order, each with a stable ID, title, lesson, cards, and problems linked to those cards. Each multiple-choice problem includes its own ID, prompt, choices, zero-based correctIndex and explanation. The app validates and imports content transactionally into SQLite. Keep existing IDs and their content immutable because saved answers refer to those IDs. Use new IDs for new material.

Daily selection prioritizes the assigned lesson, the weakest attempted concept by first-attempt accuracy, and another studied concept. Within a concept, difficulty adjusts based on prior accuracy after at least three attempts. Unseen problems are preferred within the target difficulty. A generated lesson and question can be added before the student finishes the lesson or answers a question that day, then the assigned set stays fixed. Due flashcards are shown before unseen cards from the current or completed lessons.


## Cloud AI setup

The bundled curriculum works immediately. To enable personalized generation, deploy the [gateway](server/main.py) behind HTTPS with token authentication (the [Dockerfile](server/Dockerfile) is in the `server` directory). Set these environment variables using the host's secret settings.

- `OPENAI_API_KEY` — your OpenAI API key, held by the gateway.
- `HEATLAB_TOKEN` — a long random access token for your family’s gateway.
- `OPENAI_MODEL` — optional model override, defaults to [gpt-4.1-mini](https://developers.openai.com/api/docs/models/gpt-4.1-mini).
- `PORT` — optional HTTP port behind the host’s HTTPS proxy, defaults to 8080.
- `GATEWAY_DAILY_LIMIT` — optional cap on AI generations per UTC day, defaults to 20. The count is kept in memory, so a restart resets it.

On iPhone open **Progress → Cloud AI tutor**, enter the deployed HTTPS endpoint (the base URL or the URL ending in `/daily`) and gateway access token once, then tap **Save cloud connection**. After that, opening Thermodynamics loads personalized daily material automatically. **Check connection** verifies the gateway token and whether the configured model can be retrieved from OpenAI. A successful generation also verifies that the model can actually produce content. The keychain stores the access token on the device. API generation requires an OpenAI API account with billing enabled. The gateway uses the [Responses API](https://developers.openai.com/api/docs/guides/structured-outputs) with structured output and storage disabled. Requests contain the selected curriculum text, example prompts, and aggregate scores for relevant concepts. No student name or full answer history is required.

Opening Thermodynamics for the first time each study day requests one age-appropriate lesson and one original practice question, adapted to the student's level. The finished lesson and practice progress are saved locally. While a request is running, Today and daily lesson/practice show progress, with an option to use the offline plan. If the cloud service is unavailable, HeatLab shows the connection error and uses the bundled curriculum. The student can retry a failed generation before starting the day’s study. The gateway checks response structure and the app verifies topic, difficulty, uniqueness of choices, and answer bounds. Generated explanations and scientific answers may still need review.

### Deploy on Render

1. Push the branch containing [render.yaml](render.yaml) to your Git provider. In the Render dashboard, choose **New → Blueprint**, connect the repository and select that branch.
2. Review the free Docker web service and enter `OPENAI_API_KEY` and `HEATLAB_TOKEN` when prompted. Generate a separate token with `openssl rand -hex 32` and save it for the iPhone. Apply the Blueprint. Render supplies `PORT`.
3. Open `https://<your-service>.onrender.com/healthz` using the assigned hostname. A running gateway returns `{"status": "ok"}` without contacting OpenAI. An unauthenticated request to `/health` should return HTTP 401.
4. Save the base HTTPS URL and `HEATLAB_TOKEN` in **Progress → Cloud AI tutor** and tap **Check connection**. If needed, set `OPENAI_MODEL` in Render to a structured-output model available to your account. Open Thermodynamics on a fresh study day to verify generation.

The first request after [Render spins down a free instance](https://render.com/docs/free#spinning-down-on-idle) can take about a minute. The app allows 90 seconds for a connection check and 135 seconds for generation. You can choose offline study while waiting.

Run `python3 -B -m unittest discover -s server` to exercise the gateway over local HTTP with simulated OpenAI responses and disposable credentials.

## Competition practice and weekly assessments

The sample question bank covers all 135 transcribed question rows in the supplied local workbook, which indexes Belleville 2019 Divisions B and C, the standalone Thermodynamics Test, Boyceville Invitational (December 2018), and Cobra Invitational Division B (January 2019). The 20 repeated Belleville Division C rows share their Division B questions; four additional Division C questions provide advanced practice. The separate Boyceville Invite Word test is also covered, including its temperature conversion and phase subquestions. Short answers and drawing tasks are adapted to scored multiple-choice exercises. Local diagram descriptions are included in question prompts, including phase diagrams, heating curves, pressure-volume graphs and experimental setups. Ambiguous questions are clarified, and incorrect keys are corrected from the relevant physics. The catalog also includes 32 original practice questions inspired by the [2018 Tiger Invitational](https://www.scio.ly/practice-tests/ec696316-aaf4-4d84-ab1a-1b8d2a30291c) and [2019 University of Georgia Invitational](https://www.scio.ly/practice-tests/aa945298-425d-400d-abeb-d36f5a18943d), both Division C. They use Division B-relevant concepts, with new examples, values and explanations. Six include self-contained text descriptions of heating curves, pressure-volume graphs or a piston. The original figures were unavailable, so these descriptions use newly constructed diagrams and values. Calculation answers use the provided or explicitly stated constants and rounded values. Stable sample IDs identify the source. The curriculum map records completed units, shows difficulty and first-attempt accuracy per concept, and keeps a mistake notebook.

Weekly challenge is available from Today or Practice. It selects up to ten questions across studied concepts, saves the current week's assignment and answer selections, and shows correct answers and worked explanations after submission. Submitted scores remain in Progress. Weekly tests are untimed in this release. Use a deployed gateway and a disposable study database to verify cloud generation end-to-end on a device.
