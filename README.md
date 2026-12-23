# HeatLab

Offline Science Olympiad practice for iPhone. The pilot includes a temperature lesson, six cards and six multiple-choice problems. Today links to Learn, Cards, Practice and Progress. Three problems rotate daily. Each set is saved locally. Progress counts first attempts and lists missed questions with solutions.

## Check the interface

- On a small iPhone, open Today, finish the lesson and reveal a card. Choose Again and check that the card returns at the end of the session.
- Answer incorrectly, retry correctly, then reopen the app. Check the original score and notebook entry under Progress.
- Rotate the device and increase text to an accessibility size. Check that study tiles and rating buttons stack, long prompts wrap, and all actions remain reachable by scrolling.
- Check light and dark appearance and use VoiceOver to read the diagram and answer feedback.

## Run on iPhone Simulator

Open HeatLab.xcodeproj in full Xcode with an iOS 17 or newer simulator installed. Select the HeatLab scheme and an iPhone simulator, then press Command-R. The app compiles the storage source directly and bundles Source/Storage/schema.sql. SwiftUI, Foundation and SQLite3 come from the SDK. There are no package downloads or credentials in the app. The optional AI features call the proxy in [proxy](proxy/README.md), which holds its own key.

For a physical device, add an ignored Config/Local.xcconfig with your signing values.

    DEVELOPMENT_TEAM = YOUR_TEAM_ID
    PRODUCT_BUNDLE_IDENTIFIER = your.unique.HeatLab

## Verify storage on macOS

From the repository root with Swift 5.9 or newer and Python 3, run

    swift run StorageChecks
    python3 docs/test_schema.py

Package.swift builds the shared storage code and a command-line check. It uses a disposable database. The iPhone app uses Application Support/HeatLab/study.sqlite inside its container. A single actor serializes access. On first launch the schema transaction creates version 1. Subsequent launches preserve progress and reject unknown versions. Add numbered upgrade migrations before changing the deployed schema.

## AI practice and test corrections (online only)

Two features use Google's Gemini free tier through a small Cloudflare Worker:

- **Extra practice** on the Practice tab writes three new questions from the lesson. Answers are checked on the device and are not saved.
- **Test corrections** in the mistake notebook let the learner explain a missed answer. The AI grades it as correct, partial or incorrect, with feedback. The correction and verdict are saved locally in the notebook.

The rest of HeatLab works without internet. Deploy the proxy and set `CloudAI.baseURL` in `Source/AI/CloudAI.swift` before using these features. Until then the app reports that AI is not set up.

Schema version 2 adds the `correction` table. Existing progress is kept when the app upgrades.

## Local backend

The iPhone calls [StudyAPI](Source/Storage/StudyAPI.swift) directly. One learner uses one device. There is no HTTP listener, remote account or sync. All study operations return a refreshed Study snapshot.

| API | Behavior |
|---|---|
| start() | Authenticate when app lock is on, open storage and load today’s set. |
| perform(.load, day:) | Refresh the current local date, questions, due cards, notebook and scores. |
| perform(.finish, day:) | Record the first lesson completion. |
| perform(.rate(card, rating), day:) | Schedule an available card. Ratings 0, 1 and 2 mean Again, Hard and Got it. Again allows one extra review per session. |
| perform(.answer(problem, choice, attempt), day:) | Use zero-based problem and choice IDs and one-based attempt numbers. Matching replays return saved progress. Conflicting replays and skipped attempts fail. |
| perform(.reset, day:) | Require device authentication, clear all learner history in one transaction and create a fresh daily set. Keep content and app lock settings. |
| setAppLock(enabled) | Authenticate before changing the local lock preference. |
| lock() | Drop the session and invalidate pending results. |

Use the snapshot’s day for writes. On a stale date, reload before submitting again. Errors leave the UI free to retry. A failed transaction rolls back. A completed write can persist even if the session closes before the UI receives its result.

App lock is optional and off initially. Under Progress, enable it to require device authentication at launch and after backgrounding. Anyone who can authenticate as the device owner can unlock the app. Reset requires both the confirmation dialog and device authentication even when app lock is off. Devices without a configured authentication method cannot enable the lock or reset through the app.

StorageChecks uses isolated databases and simulated authentication outcomes. On an iPhone, verify enrollment and cancellation, background and relaunch behavior, passcode fallback and reset on disposable test data.
