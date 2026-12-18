# HeatLab

Offline Science Olympiad practice for iPhone. The pilot includes a temperature lesson, six cards and six multiple-choice problems. Today links to Learn, Cards, Practice and Progress. Three problems rotate daily. Each set is saved locally. Progress counts first attempts and lists missed questions with solutions.

## Check the interface

- On a small iPhone, open Today, finish the lesson and reveal a card. Choose Again and check that the card returns at the end of the session.
- Answer incorrectly, retry correctly, then reopen the app. Check the original score and notebook entry under Progress.
- Rotate the device and increase text to an accessibility size. Check that study tiles and rating buttons stack, long prompts wrap, and all actions remain reachable by scrolling.
- Check light and dark appearance and use VoiceOver to read the diagram and answer feedback.

## Run on iPhone Simulator

Open HeatLab.xcodeproj in full Xcode with an iOS 17 or newer simulator installed. Select the HeatLab scheme and an iPhone simulator, then press Command-R. The app compiles the storage source directly and bundles Source/Storage/schema.sql. SwiftUI, Foundation and SQLite3 come from the SDK. There are no package downloads, credentials or backend services.

For a physical device, add an ignored Config/Local.xcconfig with your signing values.

    DEVELOPMENT_TEAM = YOUR_TEAM_ID
    PRODUCT_BUNDLE_IDENTIFIER = your.unique.HeatLab

## Verify storage on macOS

From the repository root with Swift 5.9 or newer and Python 3, run

    swift run StorageChecks
    python3 docs/test_schema.py

Package.swift builds the shared storage code and a command-line check. It uses a disposable database. The iPhone app uses Application Support/HeatLab/study.sqlite inside its container. A single actor serializes access. On first launch the schema transaction creates version 1. Subsequent launches preserve progress and reject unknown versions. Add numbered upgrade migrations before changing the deployed schema.
