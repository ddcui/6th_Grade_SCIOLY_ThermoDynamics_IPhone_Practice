import Foundation
import HeatLabStorage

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
        precondition(study.problems == [0,1,2] && study.cards.isEmpty)
        _ = try await reopened.study(.finish)
        _ = try await reopened.study(.answer(0,0,1))
        _ = try await reopened.study(.answer(0,2,2))
        let saved = try await Database.testing(path).study(.rate(1,2))
        precondition(saved.completed && saved.correct == 0 && saved.total == 1 && saved.mistakes == [0] && saved.responses[0] == [0,2] && saved.cards.count == deck.count - 2)
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date())!
        let next = try await reopened.study(.load, on: tomorrow)
        precondition(next.problems == [3,4,5] && next.responses.isEmpty && next.cards.count == deck.count)
        // Simulate a store created before the PDF bank was bundled.
        try await reopened.execute("DELETE FROM problem WHERE CAST(substr(id,6) AS INTEGER) >= 6")
        try await reopened.execute("DELETE FROM card WHERE CAST(substr(id,6) AS INTEGER) >= 6")
        let expanded = try await reopened.study(.load, on: tomorrow)
        precondition(expanded.cards.count == deck.count && expanded.total == 1)
        precondition(expanded.problems == next.problems)
        let later = Calendar.current.date(byAdding: .day, value: 2, to: Date())!
        let imported = try await reopened.study(.load, on: later)
        let index = imported.problems[0]
        precondition(index == 6 && deck[index].choices.count == 5)
        let answered = try await reopened.study(.answer(index, 4, 1), on: later)
        precondition(answered.responses[index] == [4])
        try await reopened.execute("PRAGMA user_version = 3")
        do {
            _ = try Database.testing(path)
            fatalError("Newer schema accepted")
        } catch StorageError.incompatibleVersion(3) {}
        try await checkAPI()
        try await checkSchedule()
        print("Passed migration, persistence, foreign keys and newer schema rejection.")
    }

    /// Plan rules: Got it steps through 1, 3, 7, 14 and 30 days then stays at 30; Again and Hard reset; a missed problem queues its card for tomorrow unless it is already due sooner.
    static func checkSchedule() async throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        func noon(_ year: Int, _ month: Int, _ day: Int) -> Date {
            calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
        }
        func add(_ days: Int, _ date: Date) -> Date { calendar.date(byAdding: .day, value: days, to: date)! }
        let db = try Database.testing(":memory:")
        func due(_ card: Int, on date: Date) async throws -> Bool {
            try await db.study(.load, on: date).cards.contains(card)
        }
        func expect(_ condition: Bool, _ message: String) {
            if !condition { fatalError(message) }
        }
        // Starts the day before the US daylight saving change on 8 March 2026.
        var day = noon(2026, 3, 7)
        _ = try await db.study(.finish, on: day)
        for interval in [1, 3, 7, 14, 30, 30] {
            _ = try await db.study(.rate(3, 2), on: day)
            expect(!(try await due(3, on: day)), "Rated card due the same day")
            for gap in 1..<interval {
                let early = try await due(3, on: add(gap, day))
                expect(!early, "Card due early")
            }
            day = add(interval, day)
            let ready = try await due(3, on: day)
            expect(ready, "Card not due after \(interval) days")
        }
        // Again and Hard both reset to one day, whatever the previous step was.
        _ = try await db.study(.rate(3, 0), on: day)
        let againDue = try await due(3, on: add(1, day))
        expect(againDue, "Again not due tomorrow")
        day = add(1, day)
        _ = try await db.study(.rate(3, 2), on: day)
        _ = try await db.study(.rate(3, 1), on: day)
        let hardDue = try await due(3, on: add(1, day))
        expect(hardDue, "Hard not due tomorrow")
        // A wrong first answer pulls card 0 back to tomorrow, even after two Got it ratings.
        let start = noon(2026, 4, 1)
        _ = try await db.study(.finish, on: start)
        let assigned = try await db.study(.load, on: start).problems[0]
        _ = try await db.study(.rate(assigned, 2), on: start)
        _ = try await db.study(.rate(assigned, 2), on: start)
        let waiting = try await due(assigned, on: add(1, start))
        expect(!waiting, "Got it twice should wait three days")
        _ = try await db.study(.answer(assigned, 1, 1), on: start)
        let queued = try await due(assigned, on: add(1, start))
        expect(queued, "Missed problem not queued for tomorrow")
        _ = try await db.study(.rate(assigned, 2), on: add(1, start))
        let restarted = try await due(assigned, on: add(1, start))
        expect(!restarted, "Missed card did not restart at step one")
        let oneDayLater = try await due(assigned, on: add(2, start))
        expect(oneDayLater, "Missed card not due after one day")
        print("Passed review intervals, Again and Hard resets, missed-problem queueing and daylight saving dates.")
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
        let answer = Action.answer(0, 0, 1)
        _ = try await api.perform(answer, day: day)
        let replay = try await api.perform(answer, day: day)
        precondition(replay.responses[0] == [0] && replay.total == 1)
        do {
            _ = try await api.perform(.answer(0, 1, 1), day: day)
            fatalError("Conflicting replay accepted")
        } catch StudyError.conflict {}
        for invalid in [Action.answer(1,0,2), .answer(0,-1,2), .answer(5,0,1), .rate(-1,1)] {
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
        // Cards become reviewable once the lesson is complete.
        _ = try await api.perform(.rate(2, 0), day: day)
        _ = try await api.perform(.rate(2, 2), day: day)
        do {
            _ = try await api.perform(.rate(2, 2), day: day)
            fatalError("Repeated rating accepted")
        } catch StudyError.invalidRequest {}
        let graded = try await api.saveCorrection(problem: 0, response: "Water warms, so it lost heat.", verdict: "partial", feedback: "Good start. Explain why the spoon is cooler.")
        precondition(graded.corrections[0] == Correction(response: "Water warms, so it lost heat.", verdict: "partial", feedback: "Good start. Explain why the spoon is cooler."))
        let regraded = try await api.saveCorrection(problem: 0, response: "Heat moves from hot to cold.", verdict: "correct", feedback: "Yes.")
        precondition(regraded.corrections[0]?.verdict == "correct" && regraded.corrections.count == 1)
        for rejected in [(3, "Any", "correct"), (0, "", "correct"), (0, "Any", "maybe")] {
            do {
                _ = try await api.saveCorrection(problem: rejected.0, response: rejected.1, verdict: rejected.2, feedback: "Ok")
                fatalError("Invalid correction accepted")
            } catch StudyError.invalidRequest {}
        }
        try await db.execute("CREATE TRIGGER reject_reset BEFORE DELETE ON review BEGIN SELECT RAISE(ABORT,'test'); END")
        do {
            _ = try await api.perform(.reset, day: day)
            fatalError("Expected reset failure")
        } catch StorageError.sqlite {}
        let preserved = try await api.perform(.load, day: day)
        precondition(preserved.completed && preserved.total == 1)
        try await db.execute("DROP TRIGGER reject_reset")
        let cleared = try await api.perform(.reset, day: day)
        precondition(!cleared.completed && cleared.total == 0 && cleared.cards.isEmpty)
        precondition(cleared.mistakes.isEmpty && cleared.corrections.isEmpty && cleared.problems.count == 3 && api.requiresUnlock)
        try await api.setAppLock(false)
        precondition(!api.requiresUnlock)
        print("Passed API validation, replay, session, authentication and transactional reset checks.")
    }
}
