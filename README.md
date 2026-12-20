# HeatLab

Offline Science Olympiad practice for iPhone. The bundled catalog includes six thermodynamics lessons, 21 flashcards and 36 original multiple-choice practice problems. Today links to Learn, Cards, Practice and Progress. Each day selects the next unfinished lesson, practice across current and previously studied concepts, and due flashcards. The app saves the lesson and three questions for that date. Progress counts first attempts by concept and lists missed questions with solutions.

## Check the interface

- On a small iPhone, open Today, finish the lesson and reveal a card. Choose Again and check that the card returns at the end of the session.
- Answer incorrectly, retry correctly, then reopen the app. Check the original score and notebook entry under Progress.
- Rotate the device and increase text to an accessibility size. Check that study tiles and rating buttons stack, long prompts wrap, and all actions remain reachable by scrolling.
- Check light and dark appearance and use VoiceOver to read the diagram and answer feedback.

## Run on iPhone Simulator

Open HeatLab.xcodeproj in full Xcode with an iOS 17 or newer simulator installed. Select the HeatLab scheme and an iPhone simulator, then press Command-R. The app compiles the storage source directly and bundles Source/Storage/schema.sql and catalog.json. SwiftUI, Foundation and SQLite3 come from the SDK. There are no package downloads, credentials or backend services.

For a physical device, add an ignored Config/Local.xcconfig with your signing values.

    DEVELOPMENT_TEAM = YOUR_TEAM_ID
    PRODUCT_BUNDLE_IDENTIFIER = your.unique.HeatLab

## Verify storage on macOS

From the repository root with Swift 5.9 or newer and Python 3, run

    swift run StorageChecks
    python3 docs/test_schema.py

Package.swift builds the shared storage code and a command-line check. It uses a disposable database. The iPhone app uses Application Support/HeatLab/study.sqlite inside its container. A single actor serializes access. On first launch the schema transaction creates version 1, then upgrades to version 2 for saved daily lessons. Existing version-one progress and question IDs are preserved. Subsequent launches reject unknown versions. Add numbered upgrade migrations before changing the deployed schema.

## Local backend

The iPhone calls [StudyAPI](Source/Storage/StudyAPI.swift) directly. One learner uses one device. There is no HTTP listener, remote account or sync. All study operations return a refreshed Study snapshot.

| API | Behavior |
|---|---|
| start() | Authenticate when app lock is on, open storage and load today’s set. |
| perform(.load, day:) | Refresh the current local date, questions, due cards, notebook and scores. |
| perform(.finish, day:) | Record the first completion of the day’s assigned lesson. |
| perform(.rate(card, rating), day:) | Schedule an available card. Ratings 0, 1 and 2 mean Again, Hard and Got it. Again allows one extra review per session. |
| perform(.answer(problem, choice, attempt), day:) | Use stable string problem IDs, zero-based choice indices and one-based attempt numbers. Matching replays return saved progress. Conflicting replays and skipped attempts fail. |
| perform(.reset, day:) | Require device authentication, clear all learner history in one transaction and create a fresh daily set. Keep content and app lock settings. |
| setAppLock(enabled) | Authenticate before changing the local lock preference. |
| lock() | Drop the session and invalidate pending results. |

Use the snapshot’s day for writes. On a stale date, reload before submitting again. Errors leave the UI free to retry. A failed transaction rolls back. A completed write can persist even if the session closes before the UI receives its result.

App lock is optional and off initially. Under Progress, enable it to require device authentication at launch and after backgrounding. Anyone who can authenticate as the device owner can unlock the app. Reset requires both the confirmation dialog and device authentication even when app lock is off. Devices without a configured authentication method cannot enable the lock or reset through the app.

StorageChecks uses isolated databases and simulated authentication outcomes. On an iPhone, verify enrollment and cancellation, background and relaunch behavior, passcode fallback and reset on disposable test data.

## Expand the study catalog

Edit [catalog.json](Source/Storage/catalog.json) to add concepts in curriculum order, each with a stable ID, title, lesson, cards, and problems linked to those cards. Each multiple-choice problem includes its own ID, prompt, choices, zero-based correctIndex and explanation. The app validates and imports content transactionally into SQLite. Keep existing IDs and their content immutable because saved answers refer to those IDs. Use new IDs for new material.

Daily selection prioritizes the assigned lesson, the weakest attempted concept by first-attempt accuracy, and another studied concept. Within a concept, unseen problems are preferred, followed by the least recently assigned. The selection and lesson stay fixed throughout the day. Due flashcards are shown before unseen cards from the current or completed lessons. After the curriculum is completed, the planner assigns review lessons based on performance.
