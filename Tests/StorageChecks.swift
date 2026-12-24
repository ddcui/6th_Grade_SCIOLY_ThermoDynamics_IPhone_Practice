import Foundation
import HeatLabStorage
import UserNotifications

@main
struct StorageChecks {
    static func main() async throws {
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
        precondition(study.problems == ["heat-0","heat-1","heat-2"] && study.cards.count == 6)
        _ = try await reopened.study(.finish)
        _ = try await reopened.study(.answer("heat-0",0,1))
        _ = try await reopened.study(.answer("heat-0",2,2))
        let saved = try await Database.testing(path).study(.rate("heat-1",2))
        precondition(saved.completed && saved.correct == 0 && saved.total == 1 && saved.mistakes == ["heat-0"] && saved.responses["heat-0"] == [0,2] && saved.cards.count == 4)
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date())!
        let next = try await reopened.study(.load, on: tomorrow)
        precondition(next.lessonID == "scales" && next.responses.isEmpty && next.cards.count == 9)
        precondition(next.problems.count == 3 && Set(next.problems).isDisjoint(with: study.problems))
        precondition(next.problems.contains { next.problemCatalog[$0]?.conceptID == "pilot" })
        precondition(next.problems.contains { next.problemCatalog[$0]?.conceptID == "scales" })
        let stable = try await reopened.study(.load, on: tomorrow)
        precondition(stable.problems == next.problems && stable.lessonID == next.lessonID)
        try await reopened.execute("PRAGMA user_version = 4")
        do {
            _ = try Database.testing(path)
            fatalError("Newer schema accepted")
        } catch StorageError.incompatibleVersion(4) {}
        try await checkMigrationAndPlanner(path: path + ".legacy")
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


    static func checkMigrationAndPlanner(path: String) async throws {
        defer { try? FileManager.default.removeItem(atPath: path) }
        let date = Date()
        let calendar = Calendar.current
        let original = try Database.testing(path)
        let first = try await original.study(.load, on: date)
        _ = try await original.study(.finish, on: date)
        _ = try await original.study(.answer("heat-0", 0, 1), on: date)
        // Recreate the version-one schema with the original pilot ids and history.
        try await original.execute("""
            DROP TABLE weekly_item;
            DROP TABLE weekly_test;
            DROP TABLE daily_content;
            DROP TABLE problem_metadata;
            DROP TABLE daily_lesson;
            DELETE FROM problem WHERE id NOT LIKE 'heat-%';
            DELETE FROM card WHERE id NOT LIKE 'heat-%';
            DELETE FROM concept WHERE id != 'pilot';
            PRAGMA user_version=1;
            """)
        let upgraded = try Database.testing(path)
        let restored = try await upgraded.study(.load, on: date)
        precondition(restored.problems == first.problems && restored.completed)
        precondition(restored.responses["heat-0"] == [0] && restored.mistakes == ["heat-0"])
        precondition(restored.lessons.count == 11 && restored.problemCatalog.count == 201)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: date)!
        let second = try await upgraded.study(.load, on: tomorrow)
        precondition(second.lessonID == "scales")
        _ = try await upgraded.study(.finish, on: tomorrow)
        let conversion = second.problems.first { second.problemCatalog[$0]?.conceptID == "scales" }!
        _ = try await upgraded.study(.answer(conversion, second.problemCatalog[conversion]!.answer, 1), on: tomorrow)
        let dayThree = calendar.date(byAdding: .day, value: 2, to: date)!
        let third = try await upgraded.study(.load, on: dayThree)
        precondition(third.lessonID == "transfer")
        let topics = third.problems.map { third.problemCatalog[$0]!.conceptID }
        precondition(topics == ["transfer", "pilot", "scales"])
        precondition(Set(third.problems).isDisjoint(with: Set(first.problems + second.problems)))
        let resumed = try await Database.testing(path).study(.load, on: dayThree)
        precondition(resumed.problems == third.problems && resumed.lessonID == third.lessonID)
        print("Passed version-one upgrade, new content import, adaptive topic selection and stable daily plans.")
    }

    static func checkCloudAndWeekly() async throws {
        let db = try Database.testing(":memory:")
        let initial = try await db.study(.load)
        let request = initial.generationRequest!
        let response = """
            {"lesson":"Temperature measures the average kinetic energy of particles. A warm cup has particles that move faster than a cold cup. Imagine a cup of tea cooling on a table.","questions":[{"conceptID":"pilot","prompt":"Which particles move faster on average?","choices":["Warm water particles","Cool water particles","Neither","Only solid particles"],"correctIndex":0,"explanation":"Higher temperature means higher average kinetic energy.","difficulty":1}]}
            """
        let generated = try JSONDecoder().decode(GeneratedDaily.self, from: Data(response.utf8))
        let installed = try await db.study(.installDaily(request,generated))
        precondition(installed.generatedLesson == generated.lesson && installed.problems.prefix(2) == initial.problems.prefix(2))
        precondition(installed.problemCatalog[installed.problems[2]]?.source == "Cloud AI")
        let resumed = try await db.study(.load)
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
        precondition(reset.generatedLesson == nil && reset.weekly == nil && reset.weeklyHistory.isEmpty)
        print("Passed cloud content persistence, curriculum completion, weekly tests and reset.")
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
        let answer = Action.answer("heat-0", 0, 1)
        _ = try await api.perform(answer, day: day)
        let replay = try await api.perform(answer, day: day)
        precondition(replay.responses["heat-0"] == [0] && replay.total == 1)
        do {
            _ = try await api.perform(.answer("heat-0", 1, 1), day: day)
            fatalError("Conflicting replay accepted")
        } catch StudyError.conflict {}
        for invalid in [Action.answer("heat-1",0,2), .answer("heat-0",-1,2), .answer("heat-5",0,1), .rate("heat--1",1)] {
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
        try await db.execute("CREATE TRIGGER reject_reset BEFORE DELETE ON review BEGIN SELECT RAISE(ABORT,'test'); END")
        do {
            _ = try await api.perform(.reset, day: day)
            fatalError("Expected reset failure")
        } catch StorageError.sqlite {}
        let preserved = try await api.perform(.load, day: day)
        precondition(preserved.completed && preserved.total == 1)
        try await db.execute("DROP TRIGGER reject_reset")
        let cleared = try await api.perform(.reset, day: day)
        precondition(!cleared.completed && cleared.total == 0 && cleared.cards.count == 6)
        precondition(cleared.mistakes.isEmpty && cleared.problems.count == 3 && api.requiresUnlock)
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
        precondition(result.completed && result.correct == 2 && result.total == 3)
        precondition(result.responses.count == 3 && result.mistakes == [initial.problems[0]])
        precondition(result.cards.isEmpty && restarted.requiresUnlock)
        print("Passed lesson, review queue, daily practice, retry and locked relaunch flow.")
    }
}
