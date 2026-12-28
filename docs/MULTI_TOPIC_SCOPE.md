# Scope: full study programs for every SciOly topic

Goal: every 2027 event page (currently a quick check) gets the same study program as Thermodynamics: lesson, flashcards, daily practice, weekly challenge, progress, and optional cloud-generated lessons.

## 1. What exists today

| Layer | Thermodynamics-specific today | Reusable as is |
|---|---|---|
| Storage (`Database.swift`) | One global curriculum in one file, `Application Support/HeatLab/study.sqlite`. Lessons, daily plan, weekly test and progress all read the whole `concept` table. | SQL engine, transactions, grading, spaced review, daily selection logic |
| Catalog (`catalog.json`) | 11 units, 26 cards, 201 problems (3,017 lines), loaded from a single resource | Import code, which validates IDs, choices and answer indices |
| Schema (`schema.sql`) | Version 1 with no topic column | Tables are generic |
| API (`StudyAPI.swift`) | Opens `Database.open()` with no topic argument | Auth, app lock, snapshot flow |
| UI (`HeatLabApp.swift`) | Dashboard title "Thermodynamics", "Today's lab" copy, `ThermalDiagram` for `pilot` only, `Page` tabs | Tabs, cards, practice, progress, weekly layouts (about 850 lines, mostly generic) |
| Cloud (`server/main.py`, `CloudStudy.swift`) | Gateway instructions say "Division B thermodynamics educator" | Request/response contract, validation, Keychain token |
| Tests (`Tests/StorageChecks.swift`) | Asserts 11 lessons, 201 problems and the `pilot` concept | Test harness |

## 2. Recommended architecture

**One SQLite file per topic.** Each event gets `Application Support/HeatLab/<topic-id>.sqlite`, and its catalog is `Source/Storage/catalogs/<topic-id>.json`. Thermodynamics keeps `study.sqlite` and its saved progress.

Why this over adding a `topic_id` column to every table:
- The existing engine runs unchanged, so the daily, review, weekly and progress rules stay correct for each topic.
- No migration touches learners' saved Thermodynamics progress. Reset affects only the topic being reset.
- Adding a column means changing about 15 queries and the weekly and daily selection. That is higher risk for the same result.

Trade-off: progress does not roll up across topics on one dashboard. A "all topics" view would need a separate summary, which can be added later.

Changes this needs:
1. `Database.open(topic:)` picks the file by topic ID. `StudyAPI` takes a topic and passes it down. `importCatalog` takes a catalog name instead of hard-coding `catalog.json`.
2. A `Topic` model: ID, title, `division` (B, C or both), catalog file, and the gateway's topic description. Build it from `Event` in `Topics.swift`.
3. `StudyHome` takes a topic. Dashboard labels, the `pilot`-only diagram and gateway calls read from the topic, not constants. `StudyHome` is created when a topic is opened. Opening Topics and choosing another event switches the store.
4. `Topics.swift` shows real progress and "Open study" for every event, not only Thermodynamics. Keep the quick check as the first card on each page.
5. Gateway: add `topic` to the daily request and build the instructions from the topic's title and division. Keep Thermodynamics' wording as the default.
6. App lock, reminders and weekly scheduling stay global. Weekly challenges are per topic, so the reminder should open the topic last studied. Decide this (see open questions).

## 3. Content

This is the main cost. Thermodynamics has 11 units, 26 cards and 201 problems. Matching that for 31 more events is about 6,000 problems, each needing checked answers.

Suggested minimum per topic, sized for a 6th grader and competition practice:
- 4 units, each with a lesson of about 150 to 250 words
- 8 to 12 flashcards, with one or two questions each
- 40 to 60 multiple-choice problems, with difficulty 1 to 3 and the source marked as `HeatLab`
- Division B and C events reuse the same file. Mark division-specific items with `division` if content differs.

Reach the minimum before expanding. The Thermodynamics program can stay at its current size.

Per-topic content checks (AGENTS.md section 4, learning rules):
- Verify each answer index, calculation, unit and explanation. Keep IDs stable (`<topic>-<unit>-<n>`).
- Check against the official 2027 event rules at the linked resources before finalizing each event.
- Writing all of it here is not verified by a human reviewer. Each topic needs a review pass before release.

## 4. Testing

- `StorageChecks`: parameterize the counts and `pilot` fixture by topic. Add checks that two topics keep separate progress, reset affects only one topic, and a catalog with a bad answer index is rejected.
- `docs/test_schema.py`: run against each topic's schema, which is unchanged.
- Gateway: test that `topic` is required, the instructions change by topic, and an unknown topic is rejected (`server/test_gateway.py` exists).
- Simulator: switch topics, finish a lesson in each, relaunch, and confirm progress stays separate.

## 5. Phases and rough sizing

| Phase | Work | Size |
|---|---|---|
| 0 | Agree on decisions in section 6 | Short |
| 1 | Storage and API per topic, tests, Thermodynamics unchanged | Medium: about 1 to 2 days of focused work |
| 2 | UI: Topic model, dashboard labels, Topics progress, navigation | Medium |
| 3 | Gateway `topic` field and tests | Small |
| 4 | Content pilot: 2 events end to end (one Life Science, one Physical Science) | Large per event: the content and review drive the schedule |
| 5 | Remaining 29 events, in batches of about 5, each reviewed | Largest; the bottleneck |

## 6. Decisions needed

1. **Content source.** Should I write the lessons and problems, drawing on the 2027 event rules and the sample tests in the workbook? Or will you supply material for some events? Writing them is fast, but they need human checking before a student uses them.
2. **Which events first.** Suggest the two events used in the pilot phase, plus any that matter for the upcoming competition.
3. **Division handling.** One file per event with division tags, or separate B and C files?
4. **Weekly challenge.** Per topic (recommended), or one weekly test across all topics?
5. **Cloud generation.** Turn it on for every topic, or only Thermodynamics at first?
6. **Commit.** Nothing is committed yet. Should this scope and the Topics change be committed to `main`, or on a branch?
