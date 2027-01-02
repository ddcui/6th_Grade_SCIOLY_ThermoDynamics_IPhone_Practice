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

    static func promptKey(_ prompt: String) -> String {
        prompt.split(whereSeparator: \.isWhitespace).joined(separator: " ").lowercased()
    }

    // These stable catalog IDs trace back to a test or key. The sample-scio
    // originals only take inspiration from past tests and have no test item.
    // Event catalogs use real-<event>-<hash> for questions keyed from the test folder.
    var randomTestSource: RandomTestSource? {
        if Self.testPrefixes.contains(where: id.hasPrefix) { return .competition }
        if source == "Cloud AI" { return .ai }
        return nil
    }

    private static let testPrefixes = [
        "wb-", "sample-local-", "sample-boyceville2018-", "sample-invite-",
        "sample-cobra2019-", "sample-belleville2019-",
        "remote-sensing-uc25-", "anatomy-and-physiology-usc26-", "real-"
    ]
}

public enum RandomTestSource: Sendable, Hashable {
    case competition, ai

    public func questionCount(selected: Int? = nil, available: Int) -> Int {
        let defaultCount = self == .competition ? 36 : 10
        return min(selected ?? defaultCount, available)
    }
}

/// A reward earned once and kept. Unit rewards come from the first completion of a unit.
/// Milestones mark 1, 3, 6 and 11 finished units, and streaks mark lessons on three consecutive days.
public struct Reward: Sendable, Identifiable, Hashable {
    public enum Kind: String, Sendable { case unit, milestone, streak }
    public static let milestoneUnits = [1, 3, 6, 11]
    public static let streakDays = 3

    public let id: String
    public let kind: Kind
    public let unitID: String?
    public let earnedAt: Date

    public init(id: String, kind: Kind, unitID: String?, earnedAt: Date) {
        self.id = id
        self.kind = kind
        self.unitID = unitID
        self.earnedAt = earnedAt
    }

    public static func milestoneID(_ units: Int) -> String { "milestone:units-\(units)" }
    public static let streakID = "streak:\(streakDays)"
}

public struct Study: Sendable {
    public var day = ""
    public var subject = "Thermodynamics"
    public var lessonID = ""
    public var lessons: [Lesson] = []
    public var rewards: [Reward] = []
    /// Reward IDs earned by the action that produced this snapshot; empty on later loads.
    public var newRewards: [String] = []
    public var cardCatalog: [Card] = []
    public var problemCatalog: [String: Problem] = [:]
    public var currentLesson: Lesson? { lessons.first { $0.id == lessonID } }
    public var completed: Bool { currentLesson?.completed ?? false }
    public var dailyFinished = false
    public var generatedLesson: String?
    public var weekly: WeeklyTest?
    public var weeklyHistory: [WeeklyResult] = []
    /// When the daily questions next change (next local midnight) and when the weekly test next changes (next Monday).
    public var nextDailyChange: Date?
    public var nextWeeklyChange: Date?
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
        return request(lesson: lessonID, practice: [last.conceptID, lessonID, lessonID])
    }

    // Random practice can request a batch even after today's assignment has started.
    public var randomTestRequest: DailyRequest? {
        guard let lesson = lessons.randomElement() else { return nil }
        let review = lessons.randomElement() ?? lesson
        return request(lesson: lesson.id, practice: [review.id, lesson.id, lesson.id])
    }

    private func request(lesson: String, practice: [String]) -> DailyRequest {
        let relevant = Set(practice)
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
        return DailyRequest(day: day, subject: subject, lessonID: lesson, topics: topics, practiceTopics: practice)
    }

    public func practiceQuestions(_ batch: GeneratedDaily, for request: DailyRequest,
                                  excluding previous: [Problem]) throws -> [Problem] {
        try batch.validate(for: request)
        var prompts = Set(problemCatalog.values.map { Problem.promptKey($0.question) })
        prompts.formUnion(previous.map { Problem.promptKey($0.question) })
        return try batch.questions.map { item in
            guard let card = cardCatalog.first(where: { $0.conceptID == item.conceptID }),
                  prompts.insert(Problem.promptKey(item.prompt)).inserted else { throw CloudStudyError.invalidContent }
            return Problem(id: "ai-" + UUID().uuidString, cardID: card.id, conceptID: item.conceptID,
                           question: item.prompt, choices: item.choices, answer: item.correctIndex,
                           why: item.explanation, difficulty: item.difficulty, source: "Cloud AI")
        }
    }

    public func randomQuestions(from source: RandomTestSource) -> [Problem] {
        let pool = problemCatalog.values.filter { $0.randomTestSource == source }
        guard source == .ai else { return pool }
        // Separate daily generations can save the same question under different IDs.
        var seen = Set<String>()
        return pool.filter { seen.insert(Problem.promptKey($0.question)).inserted }
    }

    public func randomTest(count: Int, from source: RandomTestSource? = nil) -> RandomTest? {
        let pool = source.map { randomQuestions(from: $0) } ?? Array(problemCatalog.values)
        return RandomTest.draw(count: count, from: pool)
    }

    public init() {}
}

/// Independent practice session. Only a complete submission reveals a score.
public struct RandomTest: Sendable {
    public let questions: [Problem]
    public private(set) var responses: [String: Int] = [:]
    public private(set) var score: Int?

    public static func draw(count: Int, from pool: [Problem]) -> RandomTest? {
        guard count > 0, count <= pool.count else { return nil }
        return RandomTest(questions: Array(pool.shuffled().prefix(count)))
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

/// Calendar rules for when the daily questions and the weekly test change. Daily sets use the local calendar day,
/// and weekly tests use the ISO week (Monday to Sunday), the same keys the database stores.
public enum RotationSchedule {
    /// The next local midnight after `date`.
    public static func nextDailyChange(after date: Date, calendar: Calendar = Calendar(identifier: .gregorian)) -> Date? {
        guard let start = calendar.dateInterval(of: .day, for: date)?.end else { return nil }
        return start
    }

    /// The next Monday at local midnight after `date`, using the ISO week.
    public static func nextWeeklyChange(after date: Date, calendar: Calendar = Calendar(identifier: .iso8601)) -> Date? {
        calendar.dateInterval(of: .weekOfYear, for: date)?.end
    }
}

/// Formats the time left until a change: "04:12:09", or "2d 04:12:09" when a day or more remains.
/// Negative intervals show zero.
public func countdownText(_ seconds: TimeInterval) -> String {
    let total = max(0, Int(seconds.rounded(.down)))
    let days = total / 86_400
    let clock = String(format: "%02d:%02d:%02d", total % 86_400 / 3_600, total % 3_600 / 60, total % 60)
    return days > 0 ? "\(days)d \(clock)" : clock
}
