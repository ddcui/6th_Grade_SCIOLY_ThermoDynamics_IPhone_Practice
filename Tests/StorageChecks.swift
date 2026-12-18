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
        precondition(study.problems == [0,1,2] && study.cards.count == 6)
        _ = try await reopened.study(.finish)
        _ = try await reopened.study(.answer(0,0,1))
        _ = try await reopened.study(.answer(0,2,2))
        let saved = try await Database.testing(path).study(.rate(1,2))
        precondition(saved.completed && saved.correct == 0 && saved.total == 1 && saved.mistakes == [0] && saved.responses[0] == [0,2] && saved.cards.count == 4)
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date())!
        let next = try await reopened.study(.load, on: tomorrow)
        precondition(next.problems == [3,4,5] && next.responses.isEmpty && next.cards.count == 6)
        try await reopened.execute("PRAGMA user_version = 2")
        do {
            _ = try Database.testing(path)
            fatalError("Newer schema accepted")
        } catch StorageError.incompatibleVersion(2) {}
        try await checkAPI()
        print("Passed migration, persistence, foreign keys and newer schema rejection.")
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
        _ = try await api.perform(.rate(2, 0), day: day)
        _ = try await api.perform(.rate(2, 2), day: day)
        do {
            _ = try await api.perform(.rate(2, 2), day: day)
            fatalError("Repeated rating accepted")
        } catch StudyError.invalidRequest {}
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
        try await db.execute("CREATE TRIGGER reject_reset BEFORE DELETE ON review BEGIN SELECT RAISE(ABORT,'test'); END")
        do {
            _ = try await api.perform(.reset, day: day)
            fatalError("Expected reset failure")
        } catch StorageError.sqlite {}
        let preserved = try await api.perform(.load, day: day)
        precondition(preserved.completed && preserved.total == 1)
        try await db.execute("DROP TRIGGER reject_reset")
        let cleared = try await api.perform(.reset, day: day)
        precondition(!cleared.completed && cleared.total == 0 && cleared.cards.count == deck.count)
        precondition(cleared.mistakes.isEmpty && cleared.problems.count == 3 && api.requiresUnlock)
        try await api.setAppLock(false)
        precondition(!api.requiresUnlock)
        print("Passed API validation, replay, session, authentication and transactional reset checks.")
    }
}
