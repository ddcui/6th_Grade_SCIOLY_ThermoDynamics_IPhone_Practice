import Foundation

struct CatalogConcept: Decodable {
    let id, title, lesson: String
    let cards: [CatalogCard]
}

struct CatalogCard: Decodable {
    let id, front, back: String
    let problems: [CatalogProblem]
}

struct CatalogProblem: Decodable {
    let id, prompt: String
    let choices: [String]
    let correctIndex: Int
    let explanation: String
    let difficulty: Int?
    let source: String?
}

public struct LessonContent: Sendable {
    public let explanation: String
    public let example: String?
    public let summary: String

    public init(_ text: String, personalized: String? = nil) {
        let bundled = text.components(separatedBy: "\n\nSummary\n")
        let daily = personalized?.components(separatedBy: "\n\nSummary\n") ?? bundled
        let sections = daily[0].components(separatedBy: "\n\nWorked example\n")
        explanation = sections[0]
        example = sections.count > 1 ? sections[1] : nil
        // Previously saved cloud lessons can lack a labeled summary.
        let takeaway = daily.count > 1 ? daily[1].trimmingCharacters(in: .whitespacesAndNewlines) : ""
        summary = takeaway.isEmpty ? (bundled.dropFirst().first ?? "") : takeaway
    }
}

public struct Lesson: Sendable, Identifiable {
    public let id, title, text: String
    public let completed: Bool
    public let correct, total: Int
    public var difficulty: Int {
        guard total >= 3 else { return 1 }
        let accuracy = Double(correct) / Double(total)
        return accuracy >= 0.8 ? 3 : accuracy >= 0.55 ? 2 : 1
    }
    public var level: String { ["Foundation", "Developing", "Competition"][difficulty - 1] }
}

public struct Card: Sendable, Identifiable {
    public let id, conceptID, front, back: String
}

public struct Problem: Sendable, Identifiable {
    public let id, cardID, conceptID, question: String
    public let choices: [String]
    public let answer: Int
    public let why: String
    public let difficulty: Int
    public let source: String
}

public struct Study: Sendable {
    public var day = ""
    public var subject = "Thermodynamics"
    public var lessonID = ""
    public var lessons: [Lesson] = []
    public var cardCatalog: [Card] = []
    public var problemCatalog: [String: Problem] = [:]
    public var currentLesson: Lesson? { lessons.first { $0.id == lessonID } }
    public var completed: Bool { currentLesson?.completed ?? false }
    public var dailyFinished = false
    public var generatedLesson: String?
    public var weekly: WeeklyTest?
    public var weeklyHistory: [WeeklyResult] = []
    public var completedLessons: Int { lessons.filter(\.completed).count }
    public var dailyText: String? { generatedLesson ?? currentLesson?.text }
    public var cards: [String] = []
    public var problems: [String] = []
    public var responses: [String: [Int]] = [:]
    public var extraProblems: [String] = []
    public var extraResponses: [String: Int] = [:]
    public var dailySteps: Int { 1 + problems.count }
    public var finishedSteps: Int {
        problems.filter { responses[$0]?.isEmpty == false }.count + (dailyFinished ? 1 : 0)
    }
    public var mistakes: [String] = []
    public var correct = 0
    public var total = 0
    public var generationRequest: DailyRequest? {
        guard generatedLesson == nil, !dailyFinished, responses.isEmpty,
              let last = problems.last.flatMap({ problemCatalog[$0] }) else { return nil }
        let relevant = Set([lessonID, last.conceptID])
        let topics = lessons.filter { relevant.contains($0.id) }.map { topic in
            AdaptiveTopic(id: topic.id, title: topic.title, lesson: topic.text,
                          correct: topic.correct, total: topic.total, difficulty: topic.difficulty,
                          completed: topic.completed,
                          examples: problemCatalog.values.filter { $0.conceptID == topic.id && $0.source != "Cloud AI" }
                            .sorted { a,b in
                                if a.source == b.source { return a.id < b.id }
                                return a.source != "HeatLab" && b.source == "HeatLab"
                            }.prefix(5).map(\.question))
        }
        return DailyRequest(day: day, subject: subject, lessonID: lessonID, topics: topics, practiceTopics: [last.conceptID, lessonID, lessonID])
    }
    public func randomTest(count: Int) -> RandomTest? {
        guard count > 0, count <= problemCatalog.count else { return nil }
        return RandomTest(questions: Array(problemCatalog.values.shuffled().prefix(count)))
    }

    public init() {}
}

/// Independent practice session. Only a complete submission reveals a score.
public struct RandomTest: Sendable {
    public let questions: [Problem]
    public private(set) var responses: [String: Int] = [:]
    public private(set) var score: Int?

    fileprivate init(questions: [Problem]) {
        self.questions = questions
    }

    public mutating func answer(at index: Int, choice: Int) {
        guard score == nil, questions.indices.contains(index) else { return }
        let question = questions[index]
        guard question.choices.indices.contains(choice) else { return }
        responses[question.id] = choice
    }

    public mutating func submit() {
        guard responses.count == questions.count else { return }
        score = questions.filter { responses[$0.id] == $0.answer }.count
    }
}

public enum Action: Sendable {
    case load, finish, reset, rate(String, Int), answer(String, Int, Int)
    case answerExtra(String, Int)
    case startWeekly, answerWeekly(String, Int), submitWeekly
    case installDaily(DailyRequest, GeneratedDaily)
}

public struct WeeklyTest: Sendable {
    public let week: String
    public let problems: [String]
    public let responses: [String: Int]
    public let submitted: Bool
    public let score: Int
}

public struct WeeklyResult: Sendable, Identifiable {
    public let week: String
    public let correct, total: Int
    public var id: String { week }
}
