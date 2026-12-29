# HeatLab product and engineering plan

The confirmed goal is an iPhone study app for a sixth grader preparing for Science Olympiad, starting with thermodynamics, flashcards and daily problems. The following release boundaries, algorithms and technology choices are recommendations.

## Event notes development scope

1. Add a version 6 SQLite migration to each event store. Open notes through the unlocked StudyAPI. Preserve existing assignments and scores on upgrade. Include notes in the authenticated event reset transaction.
2. Link Today and Learn to an event notebook. Show an empty state, newest edits first, title and body search, and confirmed deletion. Keep student notes separate from automatic mistake reviews.
3. Build a document editor with a title, bold, italic, underline, session undo and redo, local autosave and plain text sharing. Show save failures and let students retry before closing.
4. Check migration from version 5, formatting and Unicode after reopening, event isolation, lock, and reset rollback. On iPhone check typing, selection, search, sharing and relaunch in airplane mode.

Future work includes team permissions, comments, live coediting and synced version history. The first release stores notes on the device.

## 1. Requirements

A student should be able to open Today, finish one useful activity in a few minutes, and return later without losing work. A full session targets 20 minutes, with 3 for cards, 5 for a lesson, 7 for problems, 3 for explanations and 2 for progress. No countdown or penalty for stopping early.

| Area | First release acceptance criteria |
|---|---|
| Today | Show due count, next lesson and answered count out of five. On first launch offer the introductory lesson and beginner problems. A set is complete when all five have a first answer. |
| Learn | Offer short illustrated explanations, a worked example and a completion action. Allow reopening completed lessons. Follow the ten topics in [the curriculum](../CONTEXT.md). |
| Cards | Show overdue cards first, then unseen cards from completed lessons. Allow browsing by concept. Hide the answer until revealed. Browsing without rating leaves scheduling unchanged. |
| Daily problems | Save five distinct questions per local date. Resume the same questions and submitted answers after relaunch. Skipping days creates no extra sets. |
| Feedback | Accept a single choice or a number in the displayed unit. Reject empty, invalid or nonfinite input without using an attempt. Accept numeric answers within the stated absolute tolerance, inclusive. Show reasoning and units after submission. Allow retries. |
| Mistakes | Keep first misses with the original answer, solution and retry history. Queue the linked card for tomorrow unless already due sooner. Prefer a different question testing the same concept in a later set. |
| Progress | Show first-attempt correct count and total by concept, due cards and today's completion. Display “No attempts yet” for empty history. A retry never changes first-attempt accuracy. |
| Accessibility and privacy | Support Dynamic Type, VoiceOver labels and feedback independent of color. Complete the entire study flow in airplane mode. Collect no identity, advertising data or analytics. Provide confirmed deletion of all study history. |

### Scheduling rules

Use the device's local Gregorian calendar day at the time of the action. Add calendar days, including across daylight saving changes. Refresh Today on foreground and midnight. An open problem retains its original set date. Revisiting a date reuses its set.

- **Again** resets the step to zero, schedules tomorrow and puts the card at the end of the current session for one extra review. The last rating wins.
- **Hard** resets the step to zero and schedules tomorrow.
- **Got it** increments the step up to five. Steps one through five schedule review in 1, 3, 7, 14 and 30 days. A missed problem resets the linked step to zero.
- **Daily selection** draws three questions for the lesson and review plus two from the full event catalog. Favor reviewed workbook questions for the two bank slots. Prefer unseen questions, then the least recently assigned. Save five distinct IDs in order for the local date.

### Scope and decisions

Pilot with one English-speaking learner per device. Defer accounts, sync, AI tutoring, timed mocks, parent reporting and other events. Include insulation concepts in lessons. Decide on physical device practice after confirming the competition season and checking official rules. Confirm the family’s oldest iPhone OS and whether progress must survive device replacement before release.

## 2. Technology selection

| Choice | Reason and tradeoff |
|---|---|
| Swift, SwiftUI and Observation, proposed iOS 17 minimum | Native accessibility and a single iPhone interface. Revisit the deployment target if the pilot phone is older. |
| System SQLite3 through a Swift actor | Transactions, explicit migrations and SQL views support stable daily assignments and reproducible scores. No third-party dependencies. Bind parameters for all learner input. |
| Bundled JSON decoded with Codable, local illustrations | Reviewable lesson and problem content with offline startup. Content updates require an app release. |
| Xcode, XCTest and XCUITest | Unit tests for rules, integration tests against temporary databases and full student flows on simulator and device. |

No server is required for this pilot. Progress is local and may be lost if app data is removed. Use the app sandbox and iOS file protection for the database and sidecar files.

## 3. Architecture

Use one app target with feature folders. Keep learning rules independent of SwiftUI and storage.

    Today / Learn / Cards / Practice / Progress
                      ↓
        MainActor observable screen models
                      ↓
      Study services and injectable calendar
        ↙                              ↘
    Pure Swift rules             StudyRepository
    selection, grading,          Database actor
    review intervals                    ↑
                                 validated content import

1. At startup, migrate the store and validate bundled content before importing it transactionally. Keep the previous valid catalog if an update fails. On a failed first import, show a recovery screen and allow retry.
2. On opening Today, read or create all five slots in one serialized write. Pass date and history into the selector. Render committed rows only.
3. On submission, lock the submit action until the write returns. Grade against the assigned problem. Insert the expected attempt number and update the review queue for a first miss in one transaction. A repeated request for the same attempt reloads the saved result. On failure preserve input and allow retry.
4. On rating a card, persist the next step and due date before advancing. The extra Again queue lives only in memory. Refresh progress from committed data after each action.

## 4. Database design

[Executable SQLite schema](../Source/Storage/schema.sql) · [Schema tests](test_schema.py)

| Relationship | Responsibility |
|---|---|
| concept → many cards → many problems | Every problem maps to one review card and inherits its concept. Use stable content IDs. |
| concept → optional lesson_completion | Store the first completion time. Reopening a lesson leaves it unchanged. |
| card → optional review | No row means unseen. Index due_day for Today. |
| daily_item → many attempts | Date and slot identify one assignment. Attempt numbers start at one and increase per slot. |
| first_result and notebook views | Derive accuracy and mistake history from attempts without maintaining duplicate counters. |

Store dates as YYYY-MM-DD text and instants as UTC Unix seconds. Store responses as zero-based choice indices or normalized numeric text. Validate JSON choice arrays, answer bounds, units, explanations, illustration references and unique IDs before import. Retire superseded content with active = 0 and issue new IDs for changed questions. Keep historical rows readable. Select only active content with active ancestors.

Enable foreign keys per connection. Apply numbered migrations once and verify upgrades against populated fixtures. A confirmed reset deletes attempts, daily items, reviews and completions in that order in one transaction. Retain the bundled catalog.

Run the reference tests from the project root with `python3 docs/test_schema.py`. They exercise SQLite constraints and score history. The app must enforce complete five-slot creation, scheduling and grading.

## 5. Delivery sequence

1. **Pilot one topic.** Verify the app target in full Xcode. Ship a test build with one temperature lesson, five cards and six reviewed problems. Demonstrate a wrong answer, retry, relaunch and next-day review.
2. **Test the learning loop.** Exercise every interval, month and daylight saving boundaries, duplicate submissions, insufficient content, tolerance boundaries, offline use, reset and migration. Verify VoiceOver and large text on the pilot phone.
3. **Expand coverage.** Have a reviewer check explanations, units, difficulty and alignment with the chosen season. Add remaining topics after the learner can complete the pilot without adult guidance.
