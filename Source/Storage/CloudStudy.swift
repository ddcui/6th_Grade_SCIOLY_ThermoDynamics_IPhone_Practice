import Foundation

public struct AdaptiveTopic: Codable, Sendable {
    public let id, title, lesson: String
    public let correct, total, difficulty: Int
    public let completed: Bool
    public let examples: [String]
}

public struct DailyRequest: Codable, Sendable {
    public let day, lessonID: String
    public let topics: [AdaptiveTopic]
    public let practiceTopics: [String]
}

public struct GeneratedQuestion: Codable, Sendable {
    public let conceptID, prompt: String
    public let choices: [String]
    public let correctIndex: Int
    public let explanation: String
    public let difficulty: Int
}

public struct GeneratedDaily: Codable, Sendable {
    public let lesson: String
    public let questions: [GeneratedQuestion]

    func validate(for request: DailyRequest) throws {
        guard (80...5000).contains(lesson.count), questions.count == request.practiceTopics.count,
              Set(questions.map { $0.prompt.lowercased() }).count == questions.count else { throw CloudStudyError.invalidContent }
        for (question, topic) in zip(questions, request.practiceTopics) {
            guard question.conceptID == topic, (1...3).contains(question.difficulty),
                  question.difficulty == request.topics.first(where: { $0.id == topic })?.difficulty,
                  (10...1000).contains(question.prompt.count), (10...2000).contains(question.explanation.count),
                  question.choices.count == 4, question.choices.indices.contains(question.correctIndex),
                  question.choices.allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && $0.count <= 300 }),
                  Set(question.choices.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }).count == 4
            else { throw CloudStudyError.invalidContent }
        }
    }
}

public enum CloudStudyError: Error { case invalidEndpoint, unavailable, invalidContent, alreadyStarted }

public struct CloudStudyClient: Sendable {
    public let endpoint: URL
    public init(endpoint: String) throws {
        guard let url = URL(string: endpoint), url.scheme == "https", url.host != nil,
              url.user == nil, url.password == nil else { throw CloudStudyError.invalidEndpoint }
        self.endpoint = url
    }

    public func generate(_ content: DailyRequest, token: String) async throws -> GeneratedDaily {
        var request = URLRequest(url: endpoint, timeoutInterval: 75)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONEncoder().encode(content)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let response = response as? HTTPURLResponse, response.statusCode == 200,
              data.count < 100_000 else { throw CloudStudyError.unavailable }
        let result = try JSONDecoder().decode(GeneratedDaily.self, from: data)
        try result.validate(for: content)
        return result
    }
}
