# Work log

Status as of 2026-12-24. Repo branch: `claude-pdf-question-bank`. Open PR: #1.

## Completed

### Thermodynamics archive questions
- Read the scio.ly test archive API. Found 93 Thermodynamics tests.
- Skipped 12 tests already in the app (Boyceville, Belleville, Cobra, Yale).
- Extracted 2,429 questions from the remaining 81 tests. Removed 319 duplicates, leaving 2,110 across 79 tests (T006–T084).
- Added them to `question_bank_with_diagram_descriptions.xlsx`. Each row has a "Needs key" status unless a key was found.
- Found and downloaded the Drive test and key files for 67 tests.
- Parsed answer keys for 14 tests (225 multiple-choice questions). Each is marked "Key parsed - check".
- Fixed a column swap (Source page / Source file) in the new rows.
- Committed as `e5b04f3` and pushed to `origin/claude-pdf-question-bank`.

### Development plan, step 1 (pilot)
- HeatLab builds for the iPhone 17e simulator and launches.
- `swift run StorageChecks` and `python3 docs/test_schema.py` pass.
- Cards queue fix: unseen cards now appear only after the lesson is complete. The Cards tile reads "Unlocks after lesson" until then.
- Added `checkSchedule` to `Tests/StorageChecks.swift`: Got it intervals (1, 3, 7, 14, 30 days, capped), Again and Hard resets, missed-problem queueing, and dates across the 8 March 2026 DST change.
- Changed the rating checks in `checkAPI` to run after the lesson is finished.
- Uncommitted.

### All other archive topics
- Collected 7,321 tests across 52 topics, with 445,731 questions. Every answer is withheld (`answer: null`).
- Written to `archive_by_topic/`: one JSON file per topic plus `index.json`. 56,607 unique diagram images are referenced, none described yet. The folder is 282 MB.
- Uncommitted.

## Uncommitted changes
- `Source/App/HeatLabApp.swift`
- `Source/Storage/Database.swift`
- `Tests/StorageChecks.swift`
- `Tests/thermo_archive_questions.json`
- `archive_by_topic/`
- `docs/WORK_LOG.md`

## Open decisions and gaps
1. **Diagram descriptions:** Choose between a vision-model pass over all 56,607 images (needs approval and an API budget) and describing Thermodynamics only (about 150 images).
2. **Pilot scope:** The plan calls for one lesson, five cards and six reviewed problems. The app still ships 119 items from the imported question bank. Decide whether to limit the pilot.
3. **Answer keys:** 1,885 of the 2,110 new workbook rows still have no key. Remaining causes:
   - 38 tests with no parseable key file.
   - About 14 scanned PDFs with no text, which need OCR.
   - 15 tests with sectioned labels (for example `P2-1`) that don't match key numbering.
   - 12 unresolved links (goo.gl and single-file Drive links).
   - Free-response answers were not extracted.
4. **Not yet done from the plan:**
   - Tapping through the wrong answer, retry, relaunch and next-day review flow in the simulator.
   - An XCTest or XCUITest target. The checks are still the command-line `StorageChecks`.
   - Numeric tolerance answers. The app has no numeric problems yet.
   - Full daily-selection rules.
   - VoiceOver and large-text checks on a device.
