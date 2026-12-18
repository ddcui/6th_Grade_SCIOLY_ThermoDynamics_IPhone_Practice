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
        print("Passed migration, persistence, foreign keys and newer schema rejection.")
    }
}
