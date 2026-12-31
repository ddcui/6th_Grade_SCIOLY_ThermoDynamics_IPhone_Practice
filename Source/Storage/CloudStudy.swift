import Foundation

public struct AdaptiveTopic: Codable, Sendable {
    public let id, title, lesson: String
    public let correct, total, difficulty: Int
    public let completed: Bool
    public let examples: [String]
}

public struct DailyRequest: Codable, Sendable {
    public let day, subject, lessonID: String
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
        let prompts = questions.map { $0.prompt.split(whereSeparator: \.isWhitespace).joined(separator: " ").lowercased() }
        let examples = Set(request.topics.flatMap(\.examples).map { $0.split(whereSeparator: \.isWhitespace).joined(separator: " ").lowercased() })
        guard (400...5000).contains(lesson.trimmingCharacters(in: .whitespacesAndNewlines).count),
              examples.isDisjoint(with: prompts), questions.count == request.practiceTopics.count,
              Set(prompts).count == questions.count else { throw CloudStudyError.invalidContent }
        for (question, topic) in zip(questions, request.practiceTopics) {
            guard question.conceptID == topic, (1...3).contains(question.difficulty),
                  question.difficulty == request.topics.first(where: { $0.id == topic })?.difficulty,
                  (10...1000).contains(question.prompt.count), (30...2000).contains(question.explanation.trimmingCharacters(in: .whitespacesAndNewlines).count),
                  question.choices.count == 4, question.choices.indices.contains(question.correctIndex),
                  question.choices.allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && $0.count <= 300 }),
                  Set(question.choices.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }).count == 4
            else { throw CloudStudyError.invalidContent }
        }
    }
}

public enum CloudStudyError: Error, LocalizedError {
    case invalidEndpoint, unauthorized, unavailable, invalidContent, alreadyStarted, rateLimited, upstreamUnavailable

    public var errorDescription: String? {
        switch self {
        case .invalidEndpoint: "Enter a valid HTTPS HeatLab gateway URL."
        case .unauthorized: "The gateway access token was rejected."
        case .unavailable: "The HeatLab gateway could not be reached."
        case .invalidContent: "The AI response did not pass HeatLab’s content checks."
        case .alreadyStarted: "Today's study session has already started."
        case .rateLimited: "Cloud AI usage is temporarily limited."
        case .upstreamUnavailable: "The gateway could not reach the AI provider. Check its API credentials, model, and billing."
        }
    }
}

public struct CloudStudyClient: Sendable {
    public let endpoint: URL
    public init(endpoint: String) throws {
        guard var components = URLComponents(string: endpoint.trimmingCharacters(in: .whitespacesAndNewlines)),
              components.scheme == "https", components.host != nil,
              components.user == nil, components.password == nil,
              components.query == nil, components.fragment == nil else { throw CloudStudyError.invalidEndpoint }
        if components.path.isEmpty || components.path == "/" { components.path = "/daily" }
        guard components.path.hasSuffix("/daily"), let url = components.url else { throw CloudStudyError.invalidEndpoint }
        self.endpoint = url
    }

    public func generate(_ content: DailyRequest, token: String) async throws -> GeneratedDaily {
        // Allow a free Render instance to wake before the gateway's 60-second generation window.
        var request = URLRequest(url: endpoint, timeoutInterval: 135)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONEncoder().encode(content)
        let (data, response) = try await URLSession.shared.data(for: request)
        try Self.check(response)
        guard data.count < 100_000 else { throw CloudStudyError.invalidContent }
        guard let result = try? JSONDecoder().decode(GeneratedDaily.self, from: data) else { throw CloudStudyError.invalidContent }
        try result.validate(for: content)
        return result
    }

    public func checkConnection(token: String) async throws {
        let url = endpoint.deletingLastPathComponent().appendingPathComponent("health")
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 90)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: request)
        try Self.check(response)
        guard let health = try? JSONDecoder().decode([String: String].self, from: data),
              health["status"] == "ready" else { throw CloudStudyError.unavailable }
    }

    private static func check(_ response: URLResponse) throws {
        guard let response = response as? HTTPURLResponse else { throw CloudStudyError.unavailable }
        switch response.statusCode {
        case 200: return
        case 401, 403: throw CloudStudyError.unauthorized
        case 429: throw CloudStudyError.rateLimited
        case 502, 503: throw CloudStudyError.upstreamUnavailable
        default: throw CloudStudyError.unavailable
        }
    }
}
