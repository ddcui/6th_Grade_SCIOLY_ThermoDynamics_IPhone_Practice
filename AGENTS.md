# HeatLab development guide

Follow this workflow for every HeatLab development task. Scale the amount of planning and testing to the size of the change, and carry each task through implementation and verification.

## 1. Understand the project

HeatLab is an iPhone study app for Science Olympiad, initially focused on thermodynamics for a sixth-grade learner. The core experience works offline, with an optional cloud AI tutor.

Read `README.md` for current setup and behavior. Use `docs/PLAN.md` and `CONTEXT.md` for product background. Confirm implementation details against the current source before relying on earlier plans.

| Area | Location | Responsibility |
|---|---|---|
| User interface | `Source/App/HeatLabApp.swift` | SwiftUI screens, navigation, session state and cloud orchestration |
| Local study API | `Source/Storage/StudyAPI.swift` | Authentication, action validation and refreshed study snapshots |
| Learning and persistence | `Source/Storage/Database.swift` | SQLite transactions, curriculum selection, grading, reviews and weekly challenges |
| Study models | `Source/Storage/Pilot.swift` | Curriculum, daily assignments, actions and progress models |
| Curriculum | `Source/Storage/catalog.json` | Bundled lessons, flashcards and practice questions |
| Database schema | `Source/Storage/schema.sql` | Base schema, constraints and views |
| Cloud client | `Source/Storage/CloudStudy.swift` | HTTPS requests, response validation and error handling |
| Cloud gateway | `server/main.py`, `server/Dockerfile` | Token authentication and OpenAI structured content generation |
| Reminders | `Source/Storage/Reminders.swift` | Local notification scheduling |
| Automated checks | `Tests/StorageChecks.swift`, `docs/test_schema.py` | Storage, migration, study rules and schema verification |

The normal study flow is SwiftUI → StudyAPI → Database → updated Study snapshot → SwiftUI. The cloud client can request personalized content through the Python gateway, which calls the OpenAI API. Validated content is installed through the local study API and stored in SQLite.

## 2. Define the task

1. Identify the student or developer problem and the expected outcome.
2. Inspect the relevant source, current Git branch, and existing changes using `git status --short` and `git diff`.
3. Identify the affected screens, study rules, data models, database and cloud contracts.
4. Define observable acceptance criteria, including applicable offline, error and persistence behavior.
5. Break larger work into small, independently verifiable increments. Prioritize the core learning experience and data integrity.

## 3. Design the change

1. Decide where the new behavior belongs in the existing architecture.
2. Reuse the existing models, study actions, database transactions, visual components and error handling whenever suitable.
3. For a UI feature, outline the student journey, including loading, empty, success and relevant error states.
4. For a data change, plan compatibility with existing installations, stable identifiers and schema migrations.
5. For a cloud feature, define the request and response, validation, authentication and offline fallback before implementing it.
6. Identify the checks needed to demonstrate that the acceptance criteria are met.

## 4. Implement

1. Use the current working branch or an appropriate feature branch or isolated worktree, depending on the task. Preserve existing uncommitted work.
2. Make focused changes in the relevant files. Keep presentation, learning rules, persistence and network operations in their appropriate layers.
3. For cross-layer changes, implement the foundational data and behavior first, then the application API and UI. Keep Swift Package Manager and the Xcode target consistent when adding source files or resources.
4. Handle retries, cancellation, invalid inputs and partial failures where relevant. Keep database changes transactional.
5. Maintain SwiftUI accessibility, support for large text and small screens, and readable explanations appropriate for the learner.
6. Add or update automated checks when required to cover new behavior or a specific regression. Update existing documentation when setup, behavior or an interface changes.

### Learning and data rules

- Preserve saved progress, stable content IDs, daily assignments and first-attempt scoring. Retries should retain the original result for progress statistics.
- Use new IDs for revised bundled questions that would change the meaning of historical answers.
- Introduce numbered database migrations for schema changes and verify an upgrade from existing data.
- Keep daily lessons and problems consistent across app relaunches. Check date changes and stale submissions when changing scheduling logic.
- Preserve offline study, spaced-repetition scheduling, mistake history, adaptive difficulty and weekly assessment behavior unless the feature explicitly changes them.
- Keep the OpenAI API key in the gateway environment and the gateway access token in the device Keychain. Validate generated content before installation.
- For curriculum changes, verify factual accuracy, calculations, units, explanation clarity, answer indices and difficulty. Check relevant competition rules when the feature depends on them.

## 5. Verify the implementation

Run the relevant existing checks from the repository root. For application, storage or curriculum changes, start with both automated checks.

```sh
swift run StorageChecks
python3 docs/test_schema.py
git diff --check
```

For Python gateway changes, also check Python syntax and exercise the affected request and response paths, including failure cases. Use mocked responses or disposable test data where practical.

For iPhone changes, open `HeatLab.xcodeproj`, select the HeatLab scheme and an available iOS 17 or newer iPhone simulator, then build and run. Inspect changed screens and complete the affected study flow. Verify physical-device behavior when the change depends on device authentication, notifications or other device-specific features.

Use this test checklist according to the areas affected by the task.

| Area | Verification |
|---|---|
| Daily study | Open Today, complete a lesson, answer questions and resume after relaunch. Confirm assigned questions stay stable throughout the day. |
| Flashcards | Rate Again, Hard and Got it. Verify review intervals and the same-session extra review. |
| Progress | Answer incorrectly, retry correctly, then check first-attempt accuracy, mistake history and saved answers. |
| Adaptive learning | Confirm topic selection and difficulty respond to study history. |
| Weekly challenge | Start, save answers, resume and submit. Verify score, explanations and saved history. |
| Database | Verify new installations, migrations from existing data, constraints and transaction rollback. Use disposable data for reset checks. |
| Cloud AI | Check a valid connection, token rejection, unavailable service, invalid content, retry and offline fallback. Exercise generation before and after daily study starts. |
| Authentication | Check lock, unlock, cancellation, backgrounding and reset confirmation when affected. |
| Notifications | Check permission outcomes, scheduling, cancellation and opening Practice from a reminder when affected. |
| Accessibility | Check small screens, large text, light and dark appearance, VoiceOver and long question prompts. |

Investigate failures, fix regressions introduced by the task and rerun the relevant checks. Record any checks that could not run and the exact blocker. Report verified results accurately.

## 6. Review and prepare delivery

1. Inspect the final diff and compare the result with every acceptance criterion.
2. Confirm all required source files, resources, migrations and documentation are included.
3. Remove temporary debugging code and unnecessary generated files. Check that credentials and private student data are excluded from version control.
4. Verify the feature through its normal user entry point, including relevant error paths.
5. Summarize the changes, tests performed, outstanding limitations and any decisions made during implementation.
6. When a commit, release or deployment is requested, prepare the corresponding Git changes or build. For a cloud release, verify gateway configuration and perform the applicable end-to-end smoke test. Use the existing signing and deployment setup for iPhone distribution.

## 7. Gather feedback and iterate

1. During student trials, observe whether the learner can complete daily study independently, understand explanations and resume interrupted sessions.
2. Use reported bugs, practice outcomes and usability feedback to identify improvements. Preserve the learner's local progress when updating the app.
3. Prioritize confirmed data loss, broken study flows and incorrect educational content, followed by usability, curriculum and feature improvements.
4. Start the next development task with a specific outcome and repeat the workflow from step 2.

## Definition of done

- The requested behavior meets the acceptance criteria.
- The implementation follows the existing architecture and preserves applicable study and data behavior.
- Relevant automated and manual checks are completed, or their specific limitations are documented.
- Documentation reflects changed functionality and developer setup.
- The final diff is reviewed and the result is ready for its requested delivery stage.
