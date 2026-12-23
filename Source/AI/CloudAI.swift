import Foundation

/// A multiple-choice question written by the AI proxy. It is shown for practice and is not saved.
public struct PracticeQuestion: Identifiable, Sendable, Equatable {
    public let id = UUID()
    public let question: String
    public let choices: [String]
    public let answer: Int
    public let explanation: String
}

/// The AI's grade for a learner's written test correction.
public struct Grade: Sendable, Equatable {
    public let verdict: String
    public let feedback: String
}

public enum CloudAIError: Error, Equatable {
    case offline, limit, busy, unavailable, notConfigured
}

/// Talks only to the HeatLab proxy in proxy/. The Gemini key never reaches the device.
public final class CloudAI: Sendable {
    /// Replace with the URL printed by `npx wrangler deploy` (see proxy/README.md).
    public static let baseURL = URL(string: "https://REPLACE-ME.workers.dev")!

    private let base: URL
    private let session: URLSession
    private let device: String

    public init(base: URL = CloudAI.baseURL, session: URLSession = .shared, defaults: UserDefaults = .standard) {
        self.base = base
        self.session = session
        let key = "HeatLab.aiDevice"
        if let saved = defaults.string(forKey: key) {
            device = saved
        } else {
            let fresh = UUID().uuidString.lowercased()
            defaults.set(fresh, forKey: key)
            device = fresh
        }
    }

    public func practice(count: Int = 3, avoid: [String]) async throws -> [PracticeQuestion] {
        struct Body: Encodable { let device: String; let count: Int; let avoid: [String] }
        struct Reply: Decodable {
            struct Item: Decodable { let question: String; let choices: [String]; let answer: Int; let explanation: String }
            let questions: [Item]
        }
        let reply: Reply = try await post("practice", Body(device: device, count: count, avoid: avoid.map { String($0.prefix(300)) }))
        let questions = reply.questions.map {
            PracticeQuestion(question: $0.question, choices: $0.choices, answer: $0.answer, explanation: $0.explanation)
        }
        guard !questions.isEmpty else { throw CloudAIError.unavailable }
        return questions
    }

    public func grade(question: String, choices: [String], answer: Int, explanation: String,
                      chosen: Int?, correction: String) async throws -> Grade {
        struct Body: Encodable {
            let device: String, question: String, choices: [String], answer: Int
            let explanation: String, chosen: Int?, correction: String
        }
        struct Reply: Decodable { let verdict: String; let feedback: String }
        let reply: Reply = try await post("correction", Body(device: device, question: question, choices: choices,
                                                              answer: answer, explanation: explanation,
                                                              chosen: chosen, correction: correction))
        return Grade(verdict: reply.verdict, feedback: reply.feedback)
    }

    private func post<Body: Encodable, Reply: Decodable>(_ path: String, _ body: Body) async throws -> Reply {
        guard base.host?.hasPrefix("REPLACE") == false else { throw CloudAIError.notConfigured }
        var request = URLRequest(url: base.appendingPathComponent(path))
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.httpBody = try JSONEncoder().encode(body)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError where error.code == .notConnectedToInternet || error.code == .networkConnectionLost {
            throw CloudAIError.offline
        } catch {
            throw CloudAIError.unavailable
        }
        guard let http = response as? HTTPURLResponse else { throw CloudAIError.unavailable }
        guard http.statusCode == 200 else {
            if http.statusCode == 429 {
                let reason = (try? JSONDecoder().decode([String: String].self, from: data))?["error"]
                throw reason == "busy" ? CloudAIError.busy : CloudAIError.limit
            }
            throw CloudAIError.unavailable
        }
        do {
            return try JSONDecoder().decode(Reply.self, from: data)
        } catch {
            throw CloudAIError.unavailable
        }
    }
}

/// Learner-facing text for any error from the AI or saving a correction.
public func aiMessage(for error: Error) -> String {
    switch error as? CloudAIError {
    case .offline: "AI needs an internet connection. The rest of HeatLab works offline."
    case .limit: "You’ve used today’s AI questions. Try again tomorrow."
    case .busy: "The AI is busy right now. Try again in a minute."
    case .notConfigured: "AI isn’t set up yet."
    case .unavailable, nil: "Couldn’t reach the AI. Try again later."
    }
}
