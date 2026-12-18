# HeatLab

Offline Science Olympiad practice for iPhone. The current build opens a local database and shows a lesson count or an empty state. See [the product plan](docs/PLAN.md) for upcoming features.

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
