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
}

public struct Lesson: Sendable, Identifiable {
    public let id, title, text: String
    public let completed: Bool
    public let correct, total: Int
}

public struct Card: Sendable, Identifiable {
    public let id, conceptID, front, back: String
}

public struct Problem: Sendable, Identifiable {
    public let id, cardID, conceptID, question: String
    public let choices: [String]
    public let answer: Int
    public let why: String
}

public struct Study: Sendable {
    public var day = ""
    public var lessonID = ""
    public var lessons: [Lesson] = []
    public var cardCatalog: [Card] = []
    public var problemCatalog: [String: Problem] = [:]
    public var currentLesson: Lesson? { lessons.first { $0.id == lessonID } }
    public var completed: Bool { currentLesson?.completed ?? false }
    public var cards: [String] = []
    public var problems: [String] = []
    public var responses: [String: [Int]] = [:]
    public var mistakes: [String] = []
    public var correct = 0
    public var total = 0
    public init() {}
}

public enum Action: Sendable {
    case load, finish, reset, rate(String, Int), answer(String, Int, Int)
}
