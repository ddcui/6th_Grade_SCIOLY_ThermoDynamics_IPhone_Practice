# Learner profile scope

## Problem

HeatLab has no record of who is studying. The title page and study screens are generic, and the app cannot greet the learner or show the grade the practice targets. Several learners can share a device, so each profile is its own record with its own progress.

## Release scope

1. **Create.** A learner can create a profile with a name and a grade. The title page shows **Create profile** until a profile exists, and **Choose profile** when others exist. Studying needs a signed-in profile. Existing installations move their progress into a profile on first launch.
2. **Edit.** The profile opens from the title page. The learner can change the name and grade at any time. Changes apply at once and survive relaunch.
3. **Greeting.** When a profile exists, the title page shows the learner's name and grade in place of the create button.
4. **Validation.** The name is trimmed and must contain 1 to 30 characters. The grade must be from 4 to 12, with 6 as the default. **Save** stays disabled until the input is valid, and a short hint explains the rule.
5. **Privacy.** The profile is stored only on the device. It is not sent to the cloud AI gateway, not included in generated content requests, and not added to notes or shared text.

## Out of scope

- Accounts, passwords or sync across devices
- Photos, birthdays, school names or contact details. Avatars are a fixed set of symbols, added in phase 1 of the roadmap in the README work log.
- Deleting a profile. Progress is kept per event, so a profile can be replaced by editing it.
- Moving the existing Division choice into the profile. It stays a device setting.
- Personalizing lessons or cloud prompts by grade. That needs a separate content decision.

## Data design

- **Storage.** `UserDefaults` under the key `HeatLab.profile`, encoded as JSON with `name` and `grade`. This matches the other device settings (`HeatLab.division`, `HeatLab.topicColors` and the app lock). It is device-wide, so it does not belong in each event's SQLite store.
- **Schema.** No SQLite migration. The database schema and its version are unchanged.
- **Compatibility.** A missing or unreadable value loads as "no profile". Existing installations keep every event's progress, notes and assignments untouched.
- **Validation on load.** A stored value that fails the same rules as input is treated as no profile, so invalid data never reaches the UI.
- **Reset.** The per-event **Reset study progress** action does not clear the profile or app lock setting.

## Acceptance criteria

1. On a fresh install, the title page shows **Create profile**. After saving a name and grade, the page shows the greeting, and it still shows after relaunch.
2. Saving with an empty or whitespace-only name is blocked. A name of 31 characters is blocked, and one of 30 characters is accepted.
3. Grades 3 and 13 are rejected. Grades 4 through 12 are accepted.
4. Editing the profile updates the greeting immediately, and Cancel discards the changes.
5. An installation with existing study progress and no profile opens normally, and its progress is unchanged.
6. Resetting an event's progress leaves the profile in place.
7. Corrupted or out-of-range stored profile data loads as no profile and does not crash the app.
8. The profile is not present in any cloud request or shared note text.

## Implementation plan

1. `Source/Storage/LearnerProfile.swift`: the model, validation, and load and save through `UserDefaults`.
2. `Source/App/ProfileEditor.swift`: the create and edit sheet.
3. `Source/App/HeatLabApp.swift`: the profile card and greeting on the title page.
4. `Tests/StorageChecks.swift`: profile validation, persistence, corrupted data, and empty defaults checks.
5. `HeatLab.xcodeproj/project.pbxproj`: entries for the two new Swift files.
6. `README.md`: profile behavior and a dated history entry.

## Verification

- `swift run StorageChecks` and `python3 docs/test_schema.py` pass.
- `xcodebuild` builds the HeatLab scheme for the iOS Simulator.
- `git diff --check` is clean.
- Manual check on a simulator, if the Simulator service is available: fresh install, create, relaunch, edit, cancel, and an invalid name. Not run if the service is unavailable.
