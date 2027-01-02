import Foundation
import HeatLabStorage

/// Checks every event catalog: it imports, supplies a daily set and a weekly test,
/// and keeps progress separate from other topics.
enum TopicChecks {
    static func checkLessons(_ lessons: [Lesson]) {
        for lesson in lessons {
            let content = LessonContent(lesson.text)
            precondition(!content.explanation.isEmpty, "Missing explanation for \(lesson.id)")
            precondition(content.example?.isEmpty == false, "Missing example for \(lesson.id)")
            precondition(!content.summary.isEmpty, "Missing summary for \(lesson.id)")
        }
    }

    static func run(folder: URL) async throws {
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        precondition(files.count == 31, "Expected one catalog per event, found \(files.count)")
        var firstTopic: Topic?
        for file in files {
            let slug = file.deletingPathExtension().lastPathComponent
            let topic = Topic(id: slug, title: slug, catalog: slug, subdirectory: "topics", databaseName: "\(slug).sqlite")
            let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).path
            defer { try? FileManager.default.removeItem(atPath: path) }
            let db = try Database.testing(path, topic: topic)
            let study = try await db.study(.load)
            checkLessons(study.lessons)
            let pastCount = ["anatomy-and-physiology": 93, "astronomy": 24, "chemistry-lab": 39, "circuit-lab": 28, "designer-genes": 54, "disease-detectives": 5, "dynamic-planet": 33, "meteorology": 10, "remote-sensing": 109, "rocks-and-minerals": 5, "solar-system": 5, "water-quality": 98][slug] ?? 0
            precondition(study.randomQuestions(from: .competition).count == pastCount)
            precondition(RandomTestSource.competition.questionCount(available: pastCount) == min(36, pastCount))
            let bundledAI = study.randomQuestions(from: .ai)
            precondition((95...105).contains(bundledAI.count), "\(slug): needs 95-105 AI-generated questions")
            precondition(bundledAI.allSatisfy { $0.id.hasPrefix("ai-bank-") && $0.source == "Cloud AI" })
            precondition((study.randomTest(count: 1, from: .competition) != nil) == (pastCount > 0))
            precondition(study.randomTestRequest?.subject == study.subject)
            precondition(study.randomTest(count: pastCount + 1, from: .competition) == nil)
            precondition(study.lessons.count >= 4, "\(slug): needs at least four units")
            precondition(Set(study.problems).count == 5 && study.cards.count >= 3, "\(slug): needs a daily set")
            precondition(study.problemCatalog.count >= 30, "\(slug): needs at least 30 problems")
            let weekly = try await db.study(.startWeekly)
            precondition(weekly.weekly?.problems.count == 10, "\(slug): needs ten weekly questions")
            if firstTopic == nil { firstTopic = topic }
        }
        // Progress in one topic must not appear in another.
        let pathA = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).path
        let pathB = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).path
        defer {
            try? FileManager.default.removeItem(atPath: pathA)
            try? FileManager.default.removeItem(atPath: pathB)
        }
        let a = try Database.testing(pathA, topic: firstTopic!)
        let b = try Database.testing(pathB, topic: .thermodynamics)
        _ = try await a.study(.finish)
        let otherTopic = try await b.study(.load)
        precondition(!otherTopic.dailyFinished && otherTopic.subject == "Thermodynamics")
        print("Passed \(files.count) event catalogs: lessons, daily sets, weekly tests and separate progress.")
    }
}
