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
        try await reopened.execute("PRAGMA user_version = 5")
        do {
            _ = try Database.testing(path)
            fatalError("Newer schema accepted")
        } catch StorageError.incompatibleVersion(5) {}
        try await checkRotation(path: path + ".rotation")
        try await checkDailyTestQuestions(path: path + ".daily-tests")
        for version in [1, 2] {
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


    /// Imported test-bank questions (IDs prefixed "wb-") must be assigned, and the three
    /// daily questions must change from one day to the next.
    static func checkDailyTestQuestions(path: String) async throws {
        defer { try? FileManager.default.removeItem(atPath: path) }
        let db = try Database.testing(path)
        let start = Date()
        var previous = Set<String>()
        var assigned = Set<String>()
        for offset in 0..<30 {
            let day = Calendar.current.date(byAdding: .day, value: offset, to: start)!
            let study = try await db.study(.load, on: day)
            precondition(study.problems.count == 3)
            let current = Set(study.problems)
            precondition(current != previous, "Daily questions did not change on day \(offset)")
            previous = current
            assigned.formUnion(current)
        }
        let testBank = assigned.filter { $0.hasPrefix("wb-") }
        // Unused test-bank questions take priority, so most of the first 30 days of daily picks come from the bank.
        precondition(testBank.count >= 60, "Only \(testBank.count) of \(assigned.count) daily questions came from the test bank")
        print("Passed daily question rotation: \(assigned.count) questions over 30 days, \(testBank.count) from the test bank.")
    }

    static func checkRotation(path: String) async throws {
        defer { try? FileManager.default.removeItem(atPath: path) }
        let db = try Database.testing(path)
        let start = Date()
        func date(_ offset: Int) -> Date {
            Calendar.current.date(byAdding: .day, value: offset, to: start)!
        }
        let initial = try await db.study(.load, on: start)
        precondition(initial.finishedSteps == 0 && initial.dailySteps == 4)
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
        precondition(done.finishedSteps == 4 && done.completedLessons == 1)
        let saved = try await Database.testing(path).study(.load, on: repeatDay)
        precondition(saved.finishedSteps == 4 && saved.problems == resumed.problems)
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
        _ = try await original.study(.finish, on: date)
        _ = try await original.study(.answer("heat-0", 0, 1), on: date)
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
        let upgraded = try Database.testing(path)
        let restored = try await upgraded.study(.load, on: date)
        precondition(restored.problems == first.problems && restored.completed && restored.finishedSteps == 2)
        precondition(restored.responses["heat-0"] == [0] && restored.mistakes == ["heat-0"])
        precondition(restored.lessons.count == 11 && restored.problemCatalog.count == 372)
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
        print("Passed version \(version) upgrade, new content import, adaptive topic selection and stable daily plans.")
    }

    static func checkCloudAndWeekly() async throws {
        let db = try Database.testing(":memory:")
        let initial = try await db.study(.load)
        let request = initial.generationRequest!
        precondition(request.practiceTopics == ["pilot", "pilot", "pilot"])
        let response = """
            {"lesson":"A metal spoon and a wooden spoon sit in the same room overnight. Predict which feels cooler. Both reach room temperature, but metal transfers energy from your warmer fingers faster. Temperature describes how hot something is. Heat is energy moving because of a temperature difference. If your hand loses 12 J to a spoon and 3 J to the air, the total loss is 12 J + 3 J = 15 J. Check that both transfers add up. Feeling cooler can mean faster transfer at the same temperature.",
             "questions":[
               {"conceptID":"pilot","prompt":"Which unit measures energy transfer?","choices":["Joule","Kelvin","Meter","Second"],"correctIndex":0,"explanation":"The joule measures energy. Kelvin measures temperature.","difficulty":1},
               {"conceptID":"pilot","prompt":"A hot bowl touches a cool tray. Which gains heat?","choices":["The bowl","The tray","Neither","Both equally"],"correctIndex":1,"explanation":"Energy flows from the warmer bowl into the cooler tray.","difficulty":1},
               {"conceptID":"pilot","prompt":"How much energy is lost if 5 J goes to air and 4 J to the table?","choices":["1 J","4 J","5 J","9 J"],"correctIndex":3,"explanation":"Both transfers remove energy. Add 5 J and 4 J to get 9 J.","difficulty":1}
             ]}
            """
        let generated = try JSONDecoder().decode(GeneratedDaily.self, from: Data(response.utf8))
        for invalid in [response.replacingOccurrences(of: generated.lesson, with: "Too short"),
                        response.replacingOccurrences(of: generated.questions[1].prompt, with: generated.questions[0].prompt)] {
            do {
                let bad = try JSONDecoder().decode(GeneratedDaily.self, from: Data(invalid.utf8))
                _ = try await db.study(.installDaily(request,bad))
                fatalError("Invalid generation accepted")
            } catch CloudStudyError.invalidContent {}
        }
        let installed = try await db.study(.installDaily(request,generated))
        precondition(installed.generatedLesson == generated.lesson && installed.problems.prefix(2) == initial.problems.prefix(2))
        precondition(installed.problemCatalog[installed.problems[2]]?.source == "Cloud AI")
        precondition(installed.extraProblems.count == 2 && installed.dailySteps == 4)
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
        try await TopicChecks.run(folder: URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Source/Storage/topics"))
    }
}
