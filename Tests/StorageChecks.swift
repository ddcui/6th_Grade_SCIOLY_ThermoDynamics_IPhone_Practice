import Foundation
import HeatLabStorage
import UserNotifications

@main
struct StorageChecks {
    static func checkRandomTest(_ study: Study) {
        let competition = study.randomQuestions(from: .competition)
        let ai = study.randomQuestions(from: .ai)
        precondition(competition.count == 413 && ai.count == 104)
        precondition(competition.allSatisfy { $0.source != "HeatLab" && !$0.source.contains("inspired") })
        let length = RandomTestSource.competition.questionCount(available: competition.count)
        precondition(length == 36)
        precondition(RandomTestSource.competition.questionCount(selected: 50, available: competition.count) == 50)
        let pastTest = study.randomTest(count: length, from: .competition)!
        let ids = Set(pastTest.questions.map(\.id))
        precondition(pastTest.questions.count == 36 && ids.count == 36)
        precondition(ids.isSubset(of: Set(competition.map(\.id))))
        precondition(RandomTestSource.ai.questionCount(available: ai.count) == 10)
        precondition(study.randomTest(count: ai.count + 1, from: .ai) == nil)
        precondition(study.randomTest(count: ai.count, from: .ai)!.questions.count == ai.count)
        precondition(study.randomTest(count: 0, from: .competition) == nil)
        precondition(study.randomTest(count: competition.count + 1, from: .competition) == nil)
        let session = study.randomTest(count: competition.count, from: .competition)!
        precondition(Set(session.questions.map(\.id)) == Set(competition.map(\.id)))
        let count = study.problemCatalog.count
        precondition(study.randomTest(count: 0) == nil)
        precondition(study.randomTest(count: count + 1) == nil)
        let full = study.randomTest(count: count)!
        precondition(Set(full.questions.map(\.id)) == Set(study.problemCatalog.keys))
        var test = study.randomTest(count: 5)!
        precondition(test.questions.count == 5 && Set(test.questions.map(\.id)).count == 5)
        test.answer(at: 0, choice: -1)
        precondition(test.responses.isEmpty)
        test.submit()
        precondition(test.score == nil)
        for (index, question) in test.questions.enumerated() {
            test.answer(at: index, choice: question.answer)
        }
        let first = test.questions[0]
        test.answer(at: 0, choice: (first.answer + 1) % first.choices.count)
        test.submit()
        precondition(test.score == 4)
        test.answer(at: 0, choice: first.answer)
        precondition(test.responses[first.id] != first.answer)
    }

    static func checkLearnerProfile() throws {
        let suite = "HeatLab.checks.profile.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LearnerProfile.legacy(from: defaults) == nil)

        let saved = try LearnerProfile(name: "  Maya  ", grade: 6)
        precondition(saved.name == "Maya" && saved.grade == 6)
        defaults.set(try saved.encoded(), forKey: LearnerProfile.key)
        precondition(LearnerProfile.legacy(from: defaults) == saved)

        let edited = try LearnerProfile(name: "Maya Chen", grade: 7)
        defaults.set(try edited.encoded(), forKey: LearnerProfile.key)
        precondition(LearnerProfile.legacy(from: defaults) == edited)

        func rejects(_ name: String, _ grade: Int, _ expected: ProfileError) {
            do {
                _ = try LearnerProfile(name: name, grade: grade)
                preconditionFailure("Accepted name \"\(name)\" with grade \(grade).")
            } catch {
                precondition((error as? ProfileError) == expected)
            }
        }
        rejects("", 6, .emptyName)
        rejects(" \n\t ", 6, .emptyName)
        rejects(String(repeating: "a", count: 31), 6, .nameTooLong)
        rejects("Maya", 3, .gradeOutOfRange)
        rejects("Maya", 13, .gradeOutOfRange)
        let longest = try LearnerProfile(name: String(repeating: "a", count: 30), grade: 4)
        precondition(longest.name.count == 30)
        let highest = try LearnerProfile(name: "Maya", grade: 12)
        precondition(highest.grade == 12)

        // Invalid stored data is treated as no profile instead of reaching the interface.
        for stored in [#"{"name":"  ","grade":6}"#, #"{"name":"Maya","grade":2}"#, #"{"name":"Maya"}"#, "not json"] {
            defaults.set(Data(stored.utf8), forKey: LearnerProfile.key)
            precondition(LearnerProfile.legacy(from: defaults) == nil)
        }

        // Avatars: a chosen symbol round-trips, profiles saved before avatars get the default,
        // and an unknown symbol falls back to the default instead of failing.
        let flask = try LearnerProfile(name: "Maya", grade: 6, avatar: "flask.fill")
        defaults.set(try flask.encoded(), forKey: LearnerProfile.key)
        precondition(LearnerProfile.legacy(from: defaults)?.avatar == "flask.fill")
        defaults.set(Data(#"{"name":"Maya","grade":6}"#.utf8), forKey: LearnerProfile.key)
        precondition(LearnerProfile.legacy(from: defaults)?.avatar == LearnerProfile.defaultAvatar)
        defaults.set(Data(#"{"name":"Maya","grade":6,"avatar":"unknown.symbol"}"#.utf8), forKey: LearnerProfile.key)
        precondition(LearnerProfile.legacy(from: defaults)?.avatar == LearnerProfile.defaultAvatar)
        let unknown = try LearnerProfile(name: "Maya", grade: 6, avatar: "nope")
        precondition(unknown.avatar == LearnerProfile.defaultAvatar)

        // Greeting follows the time of day.
        let calendar = Calendar(identifier: .gregorian)
        let greeted = try LearnerProfile(name: "Maya", grade: 6)
        func greeting(hour: Int) -> String {
            greeted.greeting(at: calendar.date(from: DateComponents(year: 2026, month: 12, day: 30, hour: hour))!,
                             calendar: calendar)
        }
        precondition(greeting(hour: 5) == "Good morning" && greeting(hour: 11) == "Good morning")
        precondition(greeting(hour: 12) == "Good afternoon" && greeting(hour: 16) == "Good afternoon")
        precondition(greeting(hour: 17) == "Good evening" && greeting(hour: 2) == "Good evening")
        print("Passed learner profile validation, persistence, edit, avatar, greeting and invalid stored data checks.")
    }

    static func checkProfileSettings() throws {
        let suite = "HeatLab.checks.settings.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        // Profiles saved before phase 2 load with the defaults for the new fields.
        defaults.set(Data(#"{"name":"Maya","grade":6,"avatar":"atom"}"#.utf8), forKey: LearnerProfile.key)
        let older = LearnerProfile.legacy(from: defaults)
        precondition(older?.division == "B" && older?.goalMinutes == 20)
        precondition(older?.favorites == [] && older?.teamName == nil && older?.competitionDate == nil)

        let calendar = Calendar.current
        let date = calendar.date(from: DateComponents(year: 2027, month: 1, day: 10))!
        let full = try LearnerProfile(name: "Maya", grade: 7, avatar: "star.fill", division: "C", goalMinutes: 45,
                                      competitionDate: date, teamName: "  Bluebirds  ", favorites: ["Botany", "Astronomy"])
        defaults.set(try full.encoded(), forKey: LearnerProfile.key)
        precondition(LearnerProfile.legacy(from: defaults) == full)
        precondition(full.teamName == "Bluebirds" && full.division == "C" && full.goalMinutes == 45)

        func rejects(_ expected: ProfileError, _ make: () throws -> LearnerProfile) {
            do {
                _ = try make()
                preconditionFailure("Accepted a value that should be rejected: \(expected).")
            } catch {
                precondition((error as? ProfileError) == expected)
            }
        }
        rejects(.invalidDivision) { try LearnerProfile(name: "Maya", grade: 6, division: "A") }
        rejects(.goalOutOfRange) { try LearnerProfile(name: "Maya", grade: 6, goalMinutes: 12) }
        rejects(.goalOutOfRange) { try LearnerProfile(name: "Maya", grade: 6, goalMinutes: 65) }
        rejects(.teamNameTooLong) { try LearnerProfile(name: "Maya", grade: 6, teamName: String(repeating: "t", count: 31)) }
        rejects(.tooManyFavorites) {
            try LearnerProfile(name: "Maya", grade: 6, favorites: ["A", "B", "C", "D", "E", "F"])
        }
        precondition(try! LearnerProfile(name: "Maya", grade: 6, goalMinutes: 10).goalMinutes == 10)
        precondition(try! LearnerProfile(name: "Maya", grade: 6, goalMinutes: 60).goalMinutes == 60)
        precondition(try! LearnerProfile(name: "Maya", grade: 6, teamName: "   ").teamName == nil)
        precondition(try! LearnerProfile(name: "Maya", grade: 6, teamName: String(repeating: "t", count: 30)).teamName?.count == 30)
        let five = try LearnerProfile(name: "Maya", grade: 6, favorites: ["A", "B", "C", "D", "E"])
        precondition(five.favorites.count == 5)
        let deduped = try LearnerProfile(name: "Maya", grade: 6, favorites: ["Botany", "Botany", " ", "Astronomy"])
        precondition(deduped.favorites == ["Botany", "Astronomy"])

        // Days until the competition: zero on the day, negative after it, nil when unset.
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 18))!
        precondition(full.daysUntilCompetition(from: now, calendar: calendar) == 10)
        precondition(full.daysUntilCompetition(from: date.addingTimeInterval(3_600), calendar: calendar) == 0)
        precondition(full.daysUntilCompetition(from: calendar.date(byAdding: .day, value: 2, to: date)!, calendar: calendar) == -2)
        precondition(older?.daysUntilCompetition(from: now, calendar: calendar) == nil)

        // A stored goal outside the allowed steps is treated as no profile.
        defaults.set(Data(#"{"name":"Maya","grade":6,"goalMinutes":12}"#.utf8), forKey: LearnerProfile.key)
        precondition(LearnerProfile.legacy(from: defaults) == nil)
        print("Passed profile division, study goal, team name, favorites and competition countdown checks.")
    }

    @MainActor
    static func checkProfiles() async throws {
        let suite = UUID().uuidString
        let preferences = UserDefaults(suiteName: suite)!
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer {
            preferences.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: folder)
        }
        let registry = LearnerRegistry(folder: folder, defaults: preferences)
        let empty = try registry.all()
        precondition(empty.isEmpty)

        // Profiles are created with their details, listed in order, and edited without changing their ID.
        let ada = try registry.create(try LearnerProfile(name: "  Ada  ", grade: 6, division: "C", favorites: ["Botany"]))
        let ben = try registry.create(try LearnerProfile(name: "Ben", grade: 7))
        let listed = try registry.all()
        precondition(ada.name == "Ada" && listed == [ada, ben])
        precondition(registry.profile(for: ada.id)?.division == "C" && registry.profile(for: ben.id)?.grade == 7)
        let edited = try LearnerProfile(name: "Ada Lovelace", grade: 7, division: "C", favorites: ["Botany"])
        try registry.saveProfile(edited, for: ada.id)
        let renamed = try registry.all().first { $0.id == ada.id }
        precondition(renamed?.name == "Ada Lovelace")
        precondition(registry.profile(for: ada.id) == edited)
        do {
            try registry.saveProfile(edited, for: "missing")
            fatalError("Unknown profile edit accepted")
        } catch StudyError.unknownLearner {}

        // Sign-in isolation: each profile opens its own study file, so Ben starts empty while Ada keeps progress.
        let adaAPI = StudyAPI.testing(preferences, registry: registry, learner: ada) { _ in true }
        let benAPI = StudyAPI.testing(preferences, registry: registry, learner: ben) { _ in true }
        let adaFirst = try await adaAPI.start()
        _ = try await adaAPI.perform(.finish, day: adaFirst.day)
        precondition(registry.databasePath(ada.id, topic: .thermodynamics) != registry.databasePath(ben.id, topic: .thermodynamics))
        let benFirst = try await benAPI.start()
        precondition(!benFirst.completed && benFirst.total == 0)
        let adaAgain = try await StudyAPI.testing(preferences, registry: registry, learner: ada) { _ in true }.start()
        precondition(adaAgain.completed && adaAgain.day == adaFirst.day)

        // Lock resume: with app lock on, a profile needs authentication before its progress loads, and resumes after it.
        let denied = StudyAPI.testing(preferences, registry: registry, learner: ada) { _ in false }
        try await adaAPI.setAppLock(true)
        do {
            _ = try await denied.start()
            fatalError("Unauthenticated profile opened")
        } catch StudyError.cancelled {}
        adaAPI.lock()
        let resumed = try await adaAPI.start()
        precondition(resumed.completed && adaAPI.requiresUnlock)
        try await adaAPI.setAppLock(false)

        // Deleting a profile removes it from the list and deletes its files and settings.
        let benPath = registry.databasePath(ben.id, topic: .thermodynamics)
        _ = try await benAPI.perform(.finish, day: benFirst.day)
        preferences.set("C", forKey: LearnerRegistry.divisionKey(ben.id))
        try registry.remove(ben.id)
        let remaining = try registry.all()
        precondition(remaining.map(\.id) == [ada.id] && !FileManager.default.fileExists(atPath: benPath))
        precondition(preferences.string(forKey: LearnerRegistry.divisionKey(ben.id)) == nil)
        do {
            try registry.remove(ben.id)
            fatalError("Removed a profile twice")
        } catch StudyError.unknownLearner {}

        // Installs from before profiles keep their progress, profile, division and My topics as the first profile.
        let legacySuite = UUID().uuidString
        let legacyDefaults = UserDefaults(suiteName: legacySuite)!
        let legacy = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: legacy, withIntermediateDirectories: true)
        defer {
            legacyDefaults.removePersistentDomain(forName: legacySuite)
            try? FileManager.default.removeItem(at: legacy)
        }
        do {
            let oldStore = try Database.testing(legacy.appendingPathComponent("study.sqlite").path)
            _ = try await oldStore.study(.finish)
        }
        FileManager.default.createFile(atPath: legacy.appendingPathComponent("heredity.sqlite").path, contents: nil)
        legacyDefaults.set(try LearnerProfile(name: "Maya", grade: 6, division: "C").encoded(), forKey: LearnerProfile.key)
        legacyDefaults.set("C", forKey: "HeatLab.division")
        legacyDefaults.set("heredity", forKey: "HeatLab.myTopics")
        let migratedRegistry = LearnerRegistry(folder: legacy, defaults: legacyDefaults)
        let migrated = try migratedRegistry.all()
        precondition(migrated.count == 1 && migrated[0].name == "Maya")
        precondition(migratedRegistry.profile(for: migrated[0].id)?.division == "C")
        precondition(legacyDefaults.string(forKey: LearnerRegistry.divisionKey(migrated[0].id)) == "C")
        precondition(legacyDefaults.string(forKey: LearnerRegistry.myTopicsKey(migrated[0].id)) == "heredity")
        precondition(legacyDefaults.data(forKey: LearnerProfile.key) == nil && legacyDefaults.string(forKey: "HeatLab.division") == nil)
        precondition(!FileManager.default.fileExists(atPath: legacy.appendingPathComponent("study.sqlite").path))
        precondition(FileManager.default.fileExists(atPath: migratedRegistry.databasePath(migrated[0].id, topic: .thermodynamics)))
        precondition(FileManager.default.fileExists(atPath: legacy.appendingPathComponent("learners/\(migrated[0].id)/heredity.sqlite").path))
        let moved = try await Database.testing(migratedRegistry.databasePath(migrated[0].id, topic: .thermodynamics)).study(.load)
        precondition(moved.completed)
        print("Passed profile creation, validation, sign-in isolation, lock resume, deletion and legacy migration checks.")
    }

    static func checkRecentLearners() throws {
        let suite = "HeatLab.checks.recent.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: folder)
        }
        let registry = LearnerRegistry(folder: folder, defaults: defaults)
        var made: [Learner] = []
        for name in ["Ana", "Ben", "Cy", "Dee", "Eli", "Fay"] {
            made.append(try registry.create(try LearnerProfile(name: name, grade: 6)))
        }
        // Without sign-ins the list keeps its own order.
        precondition(registry.ordered(made).map(\.id) == made.map(\.id))

        // The most recent sign-in comes first, and only the five most recent are kept.
        registry.recordSignIn(made[2].id)
        registry.recordSignIn(made[0].id)
        precondition(registry.ordered(made).map(\.name) == ["Ana", "Cy", "Ben", "Dee", "Eli", "Fay"])
        for learner in made.dropFirst(3) { registry.recordSignIn(learner.id) }
        precondition(registry.recentIDs() == [made[5], made[4], made[3], made[0], made[2]].map(\.id))
        // A sixth sign-in pushes out the least recent one.
        registry.recordSignIn(made[1].id)
        precondition(registry.recentIDs().count == LearnerRegistry.recentLimit)
        precondition(registry.recentIDs().first == made[1].id)
        precondition(!registry.recentIDs().contains(made[2].id))
        precondition(registry.ordered(made).first?.id == made[1].id)

        // Deleting a profile removes it from the recent list.
        try registry.remove(made[5].id)
        precondition(!registry.recentIDs().contains(made[5].id))
        print("Passed recent profile ordering, the five-profile recent limit and forgetting deleted profiles.")
    }

    static func main() async throws {
        try checkRecentLearners()
        try checkLearnerProfile()
        try checkProfileSettings()
        try await checkProfiles()
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).path
        defer { try? FileManager.default.removeItem(atPath: path) }
        do {
            let db = try Database.testing(path)
            try await db.execute("INSERT INTO concept VALUES ('t','Temperature',1,'Lesson',1)")
        }
        let reopened = try Database.testing(path)
        let count = try await reopened.conceptCount()
        precondition(count == 1)
        do {
            try await reopened.execute("INSERT INTO lesson_completion VALUES ('missing',1)")
            fatalError("Orphan accepted")
        } catch StorageError.sqlite(let reason) {
            precondition(reason.contains("FOREIGN KEY"))
        }
        let study = try await reopened.study(.load)
        precondition(study.problems.count == 5 && study.cards.count == 6)
        TopicChecks.checkLessons(study.lessons)
        checkRandomTest(study)
        let unit = study.currentLesson!
        let legacy = LessonContent(unit.text, personalized: "Saved explanation")
        precondition(legacy.explanation == "Saved explanation" && legacy.summary == LessonContent(unit.text).summary)
        let daily = LessonContent(unit.text, personalized: "Predict.\n\nWorked example\nCompare.\n\nSummary\nRecap.")
        precondition(daily.explanation == "Predict." && daily.example == "Compare." && daily.summary == "Recap.")
        let id = study.problems[0]
        let problem = study.problemCatalog[id]!
        let miss = (problem.answer + 1) % problem.choices.count
        let otherCard = study.cards.first { $0 != problem.cardID }!
        _ = try await reopened.study(.finish)
        _ = try await reopened.study(.answer(id,miss,1))
        _ = try await reopened.study(.answer(id,problem.answer,2))
        try await reopened.execute("UPDATE concept SET lesson='Earlier edition'")
        let saved = try await Database.testing(path).study(.rate(otherCard,2))
        precondition(saved.currentLesson?.text == unit.text)
        precondition(saved.problems == study.problems && saved.completed && saved.correct == 0 && saved.total == 1)
        precondition(saved.mistakes == [id] && saved.responses[id] == [miss,problem.answer] && saved.cards.count == study.cards.count - 1 - (study.cards.contains(problem.cardID) ? 1 : 0))
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date())!
        let next = try await reopened.study(.load, on: tomorrow)
        precondition(next.lessonID == "scales" && next.responses.isEmpty && !next.cards.isEmpty)
        precondition(next.problems.count == 5 && Set(next.problems).isDisjoint(with: study.problems))
        let stable = try await reopened.study(.load, on: tomorrow)
        precondition(stable.problems == next.problems && stable.lessonID == next.lessonID)
        try await reopened.execute("DROP TABLE study_note; PRAGMA user_version = 5")
        let upgraded = try Database.testing(path)
        let afterUpgrade = try await upgraded.study(.load, on: tomorrow)
        precondition(afterUpgrade.problems == stable.problems && afterUpgrade.total == stable.total)
        try await checkNotes(path: path)
        try await reopened.execute("PRAGMA user_version = 9")
        do {
            _ = try Database.testing(path)
            fatalError("Newer schema accepted")
        } catch StorageError.incompatibleVersion(9) {}
        try await checkRotation(path: path + ".rotation")
        try await checkRewards(path: path + ".rewards")
        try await checkRotationSchedule(path: path + ".schedule")
        try await checkDailyTestQuestions(path: path + ".daily-tests")
        for version in [1, 2, 4] {
            try await checkMigrationAndPlanner(path: path + ".legacy-\(version)", version: version)
        }
        try await checkAPI()
        try await checkCloudAndWeekly()
        try await checkStudyFlow(path: path + ".integration")
        let reminder = ReminderTime(Date())
        let request = Reminders.testRequest(reminder)
        let trigger = request.trigger as! UNCalendarNotificationTrigger
        precondition(trigger.repeats && trigger.dateComponents.hour == reminder.hour)
        precondition(trigger.dateComponents.minute == reminder.minute && request.identifier == Reminders.identifier)
        precondition(request.content.userInfo.isEmpty)
        print("Passed daily reminder request checks.")
        print("Passed migration, persistence, foreign keys and newer schema rejection.")
    }

    static func checkDailyTestQuestions(path: String) async throws {
        defer { try? FileManager.default.removeItem(atPath: path) }
        let db = try Database.testing(path)
        let start = Date()
        var assigned = Set<String>()
        for offset in 0..<30 {
            let day = Calendar.current.date(byAdding: .day, value: offset, to: start)!
            let study = try await db.study(.load, on: day)
            precondition(study.problems.count == 5)
            let current = Set(study.problems)
            precondition(current.count == 5 && current.isDisjoint(with: assigned), "Repeated problem on day \(offset)")
            assigned.formUnion(current)
        }
        let testBank = assigned.filter { $0.hasPrefix("wb-") }
        print("Passed daily question rotation: \(assigned.count) questions over 30 days, \(testBank.count) from the test bank.")
    }

    /// Daily questions change at local midnight and the weekly test changes on Monday, with a countdown for each.
    static func checkRotationSchedule(path: String) async throws {
        defer { try? FileManager.default.removeItem(atPath: path) }
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        var isoUTC = Calendar(identifier: .iso8601)
        isoUTC.timeZone = TimeZone(identifier: "UTC")!
        func at(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int) -> Date {
            utc.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
        }
        // 2027-01-01 is a Friday, so the next Monday is 2027-01-04.
        precondition(RotationSchedule.nextDailyChange(after: at(2027, 1, 1, 10, 30), calendar: utc) == at(2027, 1, 2, 0, 0))
        precondition(RotationSchedule.nextDailyChange(after: at(2027, 1, 1, 23, 59), calendar: utc) == at(2027, 1, 2, 0, 0))
        precondition(RotationSchedule.nextWeeklyChange(after: at(2027, 1, 1, 10, 30), calendar: isoUTC) == at(2027, 1, 4, 0, 0))
        precondition(RotationSchedule.nextWeeklyChange(after: at(2027, 1, 3, 23, 0), calendar: isoUTC) == at(2027, 1, 4, 0, 0))
        precondition(RotationSchedule.nextWeeklyChange(after: at(2027, 1, 4, 0, 0), calendar: isoUTC) == at(2027, 1, 11, 0, 0))
        precondition(countdownText(90_061) == "1d 01:01:01" && countdownText(3_725) == "01:02:05")
        precondition(countdownText(-5) == "00:00:00" && countdownText(0.4) == "00:00:00" && countdownText(86_399) == "23:59:59")

        // The stored snapshot carries both boundaries, and the weekly one falls on a Monday at local midnight.
        let db = try Database.testing(path)
        let now = Date()
        let study = try await db.study(.load, on: now)
        let daily = try unwrapDate(study.nextDailyChange)
        let weekly = try unwrapDate(study.nextWeeklyChange)
        precondition(daily > now && daily.timeIntervalSince(now) <= 86_400)
        precondition(Calendar(identifier: .gregorian).component(.hour, from: daily) == 0)
        precondition(weekly > now && weekly.timeIntervalSince(now) <= 7 * 86_400)
        precondition(Calendar(identifier: .gregorian).component(.weekday, from: weekly) == 2)
        precondition(Calendar(identifier: .gregorian).component(.hour, from: weekly) == 0)
        print("Passed daily and weekly rotation schedule and countdown checks.")
    }

    static func unwrapDate(_ date: Date?) throws -> Date {
        guard let date else { throw StorageError.invalidStore }
        return date
    }

    /// Rewards and badges: unit rewards and each badge are granted once, dated from the event that earned them,
    /// survive reopening, and are cleared by reset.
    static func checkRewards(path: String) async throws {
        let folder = path + ".folder"
        try? FileManager.default.removeItem(atPath: folder)
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(atPath: folder) }
        let storePath = folder + "/study.sqlite"
        let db = try Database.testing(storePath)
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: Date())
        /// A moment on a given day from the start of today, at the given local hour.
        func at(_ offset: Int, _ hour: Int, _ minute: Int = 0) -> Date {
            let day = calendar.date(byAdding: .day, value: offset, to: start)!
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)!
        }
        let initial = try await db.study(.load, on: at(0, 9))
        precondition(initial.rewards.isEmpty && initial.newRewards.isEmpty && initial.badges.isEmpty)

        // Day one, 7:30 AM: the first unit, the first-unit badge and Early Bird.
        let first = try await db.study(.finish, on: at(0, 7, 30))
        precondition(first.newRewards == ["unit:\(first.lessonID)"], "Unit reward: \(first.newRewards)")
        precondition(Set(first.newBadges) == ["first-unit", "early-bird"], "Day one badges: \(first.newBadges)")
        let repeated = try await db.study(.finish, on: at(0, 12))
        precondition(repeated.newRewards.isEmpty && repeated.newBadges.isEmpty, "Repeated finish granted a reward")

        // Day two and day three: lessons on consecutive days give the three-day streak and Rising Scholar.
        let second = try await db.study(.finish, on: at(1, 12))
        precondition(second.newRewards == ["unit:\(second.lessonID)"] && second.newBadges.isEmpty, "Day two: \(second.newBadges)")
        let third = try await db.study(.finish, on: at(2, 12))
        precondition(Set(third.newBadges) == ["rising-scholar", "three-in-a-row"], "Day three: \(third.newBadges)")

        // Night Owl and Sharp Shooter: all five daily questions right on the first try, answered at 10 PM.
        let nightPlan = try await db.study(.load, on: at(2, 22))
        precondition(nightPlan.problems.count == 5)
        var nightBadges: [String] = []
        for id in nightPlan.problems {
            let step = try await db.study(.answer(id, nightPlan.problemCatalog[id]!.answer, 1), on: at(2, 22))
            nightBadges += step.newBadges
        }
        precondition(Set(nightBadges) == ["night-owl", "sharp-shooter"], "Evening badges: \(nightBadges)")

        // Mistake Mender: a wrong first answer on day four, then the correct answer on a retry.
        let dayFour = try await db.study(.load, on: at(3, 9))
        let missed = dayFour.problems[0]
        let answer = dayFour.problemCatalog[missed]!.answer
        let wrong = (answer + 1) % dayFour.problemCatalog[missed]!.choices.count
        _ = try await db.study(.answer(missed, wrong, 1), on: at(3, 9))
        let retry = try await db.study(.answer(missed, answer, 2), on: at(3, 9, 5))
        precondition(retry.newBadges == ["mistake-mender"], "Retry: \(retry.newBadges)")

        // Extra Mile after finishing the lesson; Perfect Ten with a full-marks weekly test.
        _ = try await db.study(.finish, on: at(3, 9, 10))
        let extras = try await db.study(.load, on: at(3, 9, 10))
        precondition(extras.extraProblems.count == 2)
        _ = try await db.study(.answerExtra(extras.extraProblems[0], extras.problemCatalog[extras.extraProblems[0]]!.answer), on: at(3, 9, 10))
        let extraDone = try await db.study(.answerExtra(extras.extraProblems[1], extras.problemCatalog[extras.extraProblems[1]]!.answer), on: at(3, 9, 10))
        precondition(extraDone.newBadges == ["extra-mile"], "Extra practice: \(extraDone.newBadges)")
        let weekly = try await db.study(.startWeekly, on: at(3, 10))
        for id in weekly.weekly!.problems {
            _ = try await db.study(.answerWeekly(id, weekly.problemCatalog[id]!.answer), on: at(3, 10))
        }
        let submitted = try await db.study(.submitWeekly, on: at(3, 10, 30))
        precondition(submitted.newBadges == ["perfect-ten"], "Weekly: \(submitted.newBadges)")

        // Everything earned so far is saved in the event database and read by BadgeBook without opening it for writes.
        let expected: Set<String> = ["first-unit", "early-bird", "rising-scholar", "three-in-a-row", "night-owl",
                                     "sharp-shooter", "mistake-mender", "extra-mile", "perfect-ten"]
        let reopened = try await Database.testing(storePath).study(.load, on: at(3, 11))
        precondition(Set(reopened.badges.map(\.id)) == expected, "Saved badges: \(reopened.badges.map(\.id))")
        precondition(reopened.newBadges.isEmpty && reopened.rewards.count == 4, "Rewards lost on reopen")
        precondition(Set(BadgeBook.earned(in: URL(fileURLWithPath: folder)).map(\.id)) == expected, "BadgeBook mismatch")
        precondition(BadgeBook.earned(in: URL(fileURLWithPath: folder)).first { $0.id == "early-bird" }?.earnedAt == at(0, 7, 30),
                     "Early Bird must keep its time")

        // Every badge has a unique name and artwork name.
        precondition(Set(Badge.all.map(\.name)).count == Badge.all.count && Set(Badge.all.map(\.id)).count == Badge.all.count)

        // Reset clears rewards and badges with progress.
        let cleared = try await db.study(.reset, on: at(3, 12))
        precondition(cleared.rewards.isEmpty && cleared.badges.isEmpty && cleared.completedLessons == 0, "Reset kept rewards")
        precondition(BadgeBook.earned(in: URL(fileURLWithPath: folder)).isEmpty, "Reset kept badges")
        print("Passed unit rewards, badge rules, saved badges and reset.")
    }

    static func checkRotation(path: String) async throws {
        defer { try? FileManager.default.removeItem(atPath: path) }
        let db = try Database.testing(path)
        let start = Date()
        func date(_ offset: Int) -> Date {
            Calendar.current.date(byAdding: .day, value: offset, to: start)!
        }
        let initial = try await db.study(.load, on: start)
        precondition(initial.finishedSteps == 0 && initial.dailySteps == 6)
        var seen = Set<String>()
        for offset in initial.lessons.indices {
            let plan = try await db.study(.load, on: date(offset))
            precondition(seen.insert(plan.lessonID).inserted)
            precondition(plan.completedLessons == 0 && plan.finishedSteps == 0)
        }
        let repeatDay = date(initial.lessons.count + 3)
        let resumed = try await Database.testing(path).study(.load, on: repeatDay)
        precondition(resumed.lessonID == initial.lessonID && resumed.finishedSteps == 0)
        let id = resumed.problems[0]
        let answer = resumed.problemCatalog[id]!.answer
        let miss = try await db.study(.answer(id, (answer + 1) % 3, 1), on: repeatDay)
        precondition(miss.finishedSteps == 1)
        let retry = try await db.study(.answer(id, answer, 2), on: repeatDay)
        precondition(retry.finishedSteps == 1)
        for problem in resumed.problems.dropFirst() {
            _ = try await db.study(.answer(problem, resumed.problemCatalog[problem]!.answer, 1), on: repeatDay)
        }
        let done = try await db.study(.finish, on: repeatDay)
        precondition(done.finishedSteps == 6 && done.completedLessons == 1)
        let saved = try await Database.testing(path).study(.load, on: repeatDay)
        precondition(saved.finishedSteps == 6 && saved.problems == resumed.problems)
        let tomorrow = date(initial.lessons.count + 4)
        let fresh = try await db.study(.load, on: tomorrow)
        precondition(fresh.finishedSteps == 0 && fresh.completedLessons == 1)
        // Leave one unit unfinished and verify it alternates with a review.
        for offset in 1..<(initial.lessons.count - 1) {
            _ = try await db.study(.finish, on: date(initial.lessons.count + 3 + offset))
        }
        let finalDay = initial.lessons.count * 2 + 2
        let remaining = try await db.study(.load, on: date(finalDay))
        precondition(!remaining.completed && remaining.completedLessons == initial.lessons.count - 1)
        let review = try await db.study(.load, on: date(finalDay + 1))
        precondition(review.completed && review.lessonID != remaining.lessonID && review.finishedSteps == 0)
        let returned = try await db.study(.finish, on: date(finalDay + 2))
        precondition(returned.lessonID == remaining.lessonID && returned.completedLessons == initial.lessons.count)
        let nextReview = try await db.study(.load, on: date(finalDay + 3))
        precondition(nextReview.lessonID != returned.lessonID && nextReview.finishedSteps == 0)
        let old = try await db.study(.load, on: start)
        precondition(old.lessonID == initial.lessonID && old.finishedSteps == 0)
        print("Passed rotating assignments and saved daily completion checks.")
    }

    static func checkMigrationAndPlanner(path: String, version: Int) async throws {
        defer { try? FileManager.default.removeItem(atPath: path) }
        let date = Date()
        let calendar = Calendar.current
        let original = try Database.testing(path)
        let first = try await original.study(.load, on: date)
        let legacy = ["heat-0", "heat-1", "heat-2"]
        try await original.execute("""
            DELETE FROM daily_item;
            INSERT INTO daily_item VALUES ('\(first.day)',1,'heat-0'),('\(first.day)',2,'heat-1'),('\(first.day)',3,'heat-2');
            """)
        _ = try await original.study(.finish, on: date)
        _ = try await original.study(.answer("heat-0", 0, 1), on: date)
        if version == 4 {
            try await original.execute("PRAGMA user_version=4")
        } else {
            // Both the pilot and some version-two stores lack daily_lesson.
            try await original.execute("""
                DROP TABLE extra_practice;
                DROP TABLE weekly_item;
                DROP TABLE weekly_test;
                DROP TABLE daily_content;
                DROP TABLE problem_metadata;
                DROP TABLE daily_lesson;
                DELETE FROM problem WHERE id NOT LIKE 'heat-%';
                DELETE FROM card WHERE id NOT LIKE 'heat-%';
                DELETE FROM concept WHERE id != 'pilot';
                PRAGMA user_version=\(version);
                """)
        }
        let upgraded = try Database.testing(path)
        let restored = try await upgraded.study(.load, on: date)
        precondition(restored.problems == legacy && restored.dailySteps == 4 && restored.completed && restored.finishedSteps == 2)
        precondition(restored.responses["heat-0"] == [0] && restored.mistakes == ["heat-0"])
        precondition(restored.lessons.count == 11 && restored.problemCatalog.count == 585)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: date)!
        let second = try await upgraded.study(.load, on: tomorrow)
        precondition(second.lessonID == "scales")
        _ = try await upgraded.study(.finish, on: tomorrow)
        let conversion = second.problems[0]
        _ = try await upgraded.study(.answer(conversion, second.problemCatalog[conversion]!.answer, 1), on: tomorrow)
        let dayThree = calendar.date(byAdding: .day, value: 2, to: date)!
        let third = try await upgraded.study(.load, on: dayThree)
        precondition(third.lessonID == "transfer")
        precondition(third.problems.count == 5)
        precondition(Set(third.problems).isDisjoint(with: Set(legacy + second.problems)))
        let resumed = try await Database.testing(path).study(.load, on: dayThree)
        precondition(resumed.problems == third.problems && resumed.lessonID == third.lessonID)
        print("Passed version \(version) upgrade, new content import, adaptive topic selection and stable daily plans.")
    }

    static func checkCloudAndWeekly() async throws {
        let db = try Database.testing(":memory:")
        let initial = try await db.study(.load)
        let request = initial.generationRequest!
        let lastConcept = initial.problemCatalog[initial.problems.last!]!.conceptID
        precondition(request.practiceTopics == [lastConcept, "pilot", "pilot"])
        var response = """
            {"lesson":"A metal spoon and a wooden spoon sit in the same room overnight. Predict which feels cooler. Both reach room temperature, but metal transfers energy from your warmer fingers faster. Temperature describes how hot something is. Heat is energy moving because of a temperature difference. If your hand loses 12 J to a spoon and 3 J to the air, the total loss is 12 J + 3 J = 15 J. Check that both transfers add up. Feeling cooler can mean faster transfer at the same temperature.",
             "questions":[
               {"conceptID":"pilot","prompt":"Which unit measures energy transfer?","choices":["Joule","Kelvin","Meter","Second"],"correctIndex":0,"explanation":"The joule measures energy. Kelvin measures temperature.","difficulty":1},
               {"conceptID":"pilot","prompt":"A hot bowl touches a cool tray. Which gains heat?","choices":["The bowl","The tray","Neither","Both equally"],"correctIndex":1,"explanation":"Energy flows from the warmer bowl into the cooler tray.","difficulty":1},
               {"conceptID":"pilot","prompt":"How much energy is lost if 5 J goes to air and 4 J to the table?","choices":["1 J","4 J","5 J","9 J"],"correctIndex":3,"explanation":"Both transfers remove energy. Add 5 J and 4 J to get 9 J.","difficulty":1}
             ]}
            """
        // The first generated question matches the saved practice concept, which may differ from the lesson.
        let lastDifficulty = initial.lessons.first { $0.id == lastConcept }?.difficulty ?? 1
        if let range = response.range(of: "\"conceptID\":\"pilot\"") { response.replaceSubrange(range, with: "\"conceptID\":\"\(lastConcept)\"") }
        if let range = response.range(of: "\"difficulty\":1}") { response.replaceSubrange(range, with: "\"difficulty\":\(lastDifficulty)}") }
        let generated = try JSONDecoder().decode(GeneratedDaily.self, from: Data(response.utf8))
        for invalid in [response.replacingOccurrences(of: generated.lesson, with: "Too short"),
                        response.replacingOccurrences(of: generated.questions[1].prompt, with: generated.questions[0].prompt)] {
            do {
                let bad = try JSONDecoder().decode(GeneratedDaily.self, from: Data(invalid.utf8))
                _ = try await db.study(.installDaily(request,bad))
                fatalError("Invalid generation accepted")
            } catch CloudStudyError.invalidContent {}
        }
        let batch = try initial.practiceQuestions(generated, for: request, excluding: [])
        precondition(batch.count == 3 && batch.allSatisfy { $0.source == "Cloud AI" })
        var practice = RandomTest.draw(count: 3, from: batch)!
        for (index, item) in practice.questions.enumerated() {
            practice.answer(at: index, choice: item.answer)
        }
        practice.submit()
        precondition(practice.score == 3)
        do {
            _ = try initial.practiceQuestions(generated, for: request, excluding: batch)
            fatalError("Duplicate AI batch accepted")
        } catch CloudStudyError.invalidContent {}
        let installed = try await db.study(.installDaily(request,generated))
        precondition(installed.generationRequest == nil && installed.randomTestRequest?.practiceTopics.count == 3)
        precondition(installed.generatedLesson == generated.lesson && installed.problems.dropLast() == initial.problems.dropLast())
        precondition(installed.problemCatalog[installed.problems.last!]?.source == "Cloud AI")
        // The bundled AI-generated questions stay in the AI pool beside the installed batch.
        let bundledAI = Set(initial.randomQuestions(from: .ai).map(\.id))
        precondition(bundledAI.count == 104)
        let aiIDs = Set(installed.randomQuestions(from: .ai).map(\.id))
        precondition(aiIDs == bundledAI.union(installed.extraProblems + [installed.problems.last!]))
        precondition(Set(installed.randomTest(count: 3, from: .ai)!.questions.map(\.id)).isSubset(of: aiIDs))
        precondition(installed.randomQuestions(from: .competition).count == initial.randomQuestions(from: .competition).count)
        precondition(installed.extraProblems.count == 2 && installed.dailySteps == 6)
        let firstExtra = installed.extraProblems[0]
        let answered = try await db.study(.answerExtra(firstExtra, 0))
        precondition(answered.extraResponses[firstExtra] == 0 && answered.finishedSteps == 0)
        precondition(answered.total == initial.total && answered.mistakes == initial.mistakes)
        do {
            _ = try await db.study(.answerExtra(firstExtra, 1))
            fatalError("Changed an extra answer")
        } catch StudyError.conflict {}
        let resumed = try await db.study(.load)
        precondition(resumed.extraProblems == installed.extraProblems && resumed.extraResponses == answered.extraResponses)
        precondition(resumed.problems == installed.problems && resumed.generatedLesson == installed.generatedLesson)
        do {
            _ = try await db.study(.installDaily(request,generated))
            fatalError("Duplicate generation accepted")
        } catch CloudStudyError.alreadyStarted {}
        let finished = try await db.study(.finish)
        precondition(finished.dailyFinished && finished.completedLessons == 1)
        let weekly = try await db.study(.startWeekly)
        let test = weekly.weekly!
        precondition(!test.submitted && !test.problems.isEmpty && test.problems.contains { $0.hasPrefix("sample-") })
        for id in test.problems {
            _ = try await db.study(.answerWeekly(id,weekly.problemCatalog[id]!.answer))
        }
        let submitted = try await db.study(.submitWeekly)
        precondition(submitted.weekly?.score == test.problems.count && submitted.weeklyHistory.count == 1)
        let savedTest = try await db.study(.startWeekly)
        precondition(savedTest.weekly?.submitted == true && savedTest.weekly?.problems == test.problems)
        let reset = try await db.study(.reset)
        precondition(reset.extraProblems.isEmpty && reset.extraResponses.isEmpty)
        let offline = try await db.study(.finish)
        precondition(offline.extraProblems.count == 2 && Set(offline.extraProblems).isDisjoint(with: offline.problems))
        precondition(reset.generatedLesson == nil && reset.weekly == nil && reset.weeklyHistory.isEmpty)
        print("Passed cloud content persistence, curriculum completion, weekly tests and reset.")
    }

    @MainActor
    static func checkNotes(path: String) async throws {
        let suite = UUID().uuidString
        let preferences = UserDefaults(suiteName: suite)!
        defer { preferences.removePersistentDomain(forName: suite) }
        let api = StudyAPI.testing(preferences, store: try Database.testing(path)) { _ in true }
        _ = try await api.start()
        var note = StudyNote(title: "Water’s phases", text: "🧊 Heat", styles: [
            .init(range: NSRange(location: 3, length: 4), bold: true, italic: false, underline: true)
        ])
        try await api.saveNote(note)
        let second = StudyNote(text: "ΔT = 5 °C")
        try await api.saveNote(second)
        note.title = "Phase changes"
        try await api.saveNote(note)
        let reopened = StudyAPI.testing(preferences, store: try Database.testing(path)) { _ in true }
        _ = try await reopened.start()
        let saved = try await reopened.notes()
        precondition(saved == [note, second])
        precondition(note.matches("phase") && note.matches("HEAT") && !note.matches("botany"))
        let other = StudyAPI.testing(preferences, store: try Database.testing(":memory:", topic: .event("Botany"))) { _ in true }
        _ = try await other.start()
        let separate = try await other.notes()
        precondition(separate.isEmpty)
        try await api.deleteNote(note.id)
        let remaining = try await reopened.notes()
        precondition(remaining == [second])
        // Headings, lists and strikethrough survive a reopen. Word counts ignore extra spaces.
        let formatted = StudyNote(title: "Cycle", text: "Heading\nItem one\nItem two\nStruck", styles: [
            .init(range: NSRange(location: 26, length: 6), bold: false, italic: false, underline: false, strike: true)
        ], blocks: [
            .init(range: NSRange(location: 0, length: 8), kind: .heading1),
            .init(range: NSRange(location: 8, length: 9), kind: .bullet),
            .init(range: NSRange(location: 17, length: 9), kind: .numbered)
        ])
        try await api.saveNote(formatted)
        let formattedReopened = StudyAPI.testing(preferences, store: try Database.testing(path)) { _ in true }
        _ = try await formattedReopened.start()
        let formattedSaved = try await formattedReopened.notes()
        precondition(formattedSaved.contains(formatted))
        precondition(formatted.wordCount == 6 && StudyNote(text: "  two\n words  ").wordCount == 2)
        do {
            try await api.saveNote(StudyNote(text: "Short", blocks: [.init(range: NSRange(location: 0, length: 9), kind: .bullet)]))
            fatalError("Saved a block outside the text")
        } catch StudyError.invalidRequest {}
        // A note saved before strikethrough and blocks existed decodes with empty defaults.
        let legacyData = try JSONEncoder().encode(note)
        var legacy = try JSONSerialization.jsonObject(with: legacyData) as! [String: Any]
        legacy.removeValue(forKey: "blocks")
        legacy["styles"] = (legacy["styles"] as! [[String: Any]]).map { style -> [String: Any] in
            var style = style
            style.removeValue(forKey: "strike")
            return style
        }
        let decoded = try JSONDecoder().decode(StudyNote.self, from: JSONSerialization.data(withJSONObject: legacy))
        precondition(decoded == note && decoded.blocks.isEmpty)
        api.lock()
        do {
            _ = try await api.notes()
            fatalError("Read notes while locked")
        } catch StudyError.locked {}
        do {
            try await api.saveNote(note)
            fatalError("Saved while locked")
        } catch StudyError.locked {}
        print("Passed version 5 upgrade, note editing, formatting, search, persistence, deletion and lock checks.")
    }

    @MainActor
    static func checkAPI() async throws {
        let suite = UUID().uuidString
        let preferences = UserDefaults(suiteName: suite)!
        defer { preferences.removePersistentDomain(forName: suite) }
        let db = try Database.testing(":memory:")
        let api = StudyAPI.testing(preferences, store: db) { _ in true }
        let denied = StudyAPI.testing(preferences, store: db) { _ in false }
        let first = try await api.start()
        let day = first.day
        _ = try await api.perform(.rate("heat-2", 0), day: day)
        _ = try await api.perform(.rate("heat-2", 2), day: day)
        do {
            _ = try await api.perform(.rate("heat-2", 2), day: day)
            fatalError("Repeated rating accepted")
        } catch StudyError.invalidRequest {}
        let id = first.problems[0]
        let answer = Action.answer(id, 0, 1)
        _ = try await api.perform(answer, day: day)
        let replay = try await api.perform(answer, day: day)
        precondition(replay.responses[id] == [0] && replay.total == 1)
        do {
            _ = try await api.perform(.answer(id, 1, 1), day: day)
            fatalError("Conflicting replay accepted")
        } catch StudyError.conflict {}
        for invalid in [Action.answer(first.problems[1],0,2), .answer(id,-1,2), .answer("unassigned",0,1), .rate("heat--1",1)] {
            do {
                _ = try await api.perform(invalid, day: day)
                fatalError("Invalid input accepted")
            } catch StudyError.invalidRequest {}
        }
        do {
            _ = try await api.perform(.finish, day: "2000-01-01")
            fatalError("Stale change accepted")
        } catch StudyError.staleDay {}
        _ = try await denied.start()
        do {
            _ = try await denied.perform(.reset, day: day)
            fatalError("Unauthenticated reset accepted")
        } catch StudyError.cancelled {}
        denied.lock()
        try await api.setAppLock(true)
        api.lock()
        do {
            _ = try await api.perform(.load, day: day)
            fatalError("Locked read accepted")
        } catch StudyError.locked {}
        do {
            _ = try await denied.start()
            fatalError("Unlock accepted")
        } catch StudyError.cancelled {}
        let resumed = try await api.start()
        precondition(resumed.total == 1 && !resumed.completed && api.requiresUnlock)
        _ = try await api.perform(.finish, day: day)
        let note = StudyNote(text: "Keep through rollback")
        try await api.saveNote(note)
        try await db.execute("CREATE TRIGGER reject_reset BEFORE DELETE ON review BEGIN SELECT RAISE(ABORT,'test'); END")
        do {
            _ = try await api.perform(.reset, day: day)
            fatalError("Expected reset failure")
        } catch StorageError.sqlite {}
        let preserved = try await api.perform(.load, day: day)
        let retained = try await api.notes()
        precondition(retained == [note])
        precondition(preserved.completed && preserved.total == 1)
        try await db.execute("DROP TRIGGER reject_reset")
        let cleared = try await api.perform(.reset, day: day)
        let empty = try await api.notes()
        precondition(empty.isEmpty)
        precondition(!cleared.completed && cleared.total == 0 && cleared.cards.count == 6)
        precondition(cleared.mistakes.isEmpty && cleared.problems.count == 5 && api.requiresUnlock)
        try await api.setAppLock(false)
        precondition(!api.requiresUnlock)
        print("Passed API validation, replay, session, authentication and transactional reset checks.")
    }

    @MainActor
    static func checkStudyFlow(path: String) async throws {
        defer { try? FileManager.default.removeItem(atPath: path) }
        let suite = UUID().uuidString
        let preferences = UserDefaults(suiteName: suite)!
        defer { preferences.removePersistentDomain(forName: suite) }
        let api = StudyAPI.testing(preferences, store: try Database.testing(path)) { _ in true }
        let initial = try await api.start()
        let day = initial.day
        _ = try await api.perform(.finish, day: day)
        let first = initial.cards[0]
        let again = try await api.perform(.rate(first, 0), day: day)
        precondition(again.cards == Array(initial.cards.dropFirst()) + [first])
        let refresh = try await api.perform(.load, day: day)
        precondition(refresh.cards == again.cards)
        for card in refresh.cards {
            _ = try await api.perform(.rate(card, 2), day: day)
        }
        let finished = try await api.perform(.load, day: day)
        precondition(finished.cards.isEmpty)
        for (slot, problem) in finished.problems.enumerated() {
            let correct = finished.problemCatalog[problem]!.answer
            if slot == 0 {
                _ = try await api.perform(.answer(problem, (correct+1)%3, 1), day: day)
            }
            _ = try await api.perform(.answer(problem, correct, slot == 0 ? 2 : 1), day: day)
        }
        try await api.setAppLock(true)
        api.lock()
        let restarted = StudyAPI.testing(preferences, store: try Database.testing(path)) { _ in true }
        let result = try await restarted.start()
        precondition(result.completed && result.correct == 4 && result.total == 5)
        precondition(result.responses.count == 5 && result.mistakes == [initial.problems[0]])
        precondition(result.cards.isEmpty && restarted.requiresUnlock)
        print("Passed lesson, review queue, daily practice, retry and locked relaunch flow.")
        try await TopicChecks.run(folder: URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Source/Storage/topics"))
    }
}
