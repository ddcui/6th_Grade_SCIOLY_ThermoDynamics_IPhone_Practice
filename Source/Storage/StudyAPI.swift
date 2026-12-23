import Foundation
#if canImport(LocalAuthentication)
import LocalAuthentication
#endif

public enum StudyError: Error {
    case locked, cancelled, invalidRequest, conflict, staleDay
}

@MainActor
public final class StudyAPI {
    private let preferences: UserDefaults
    private let authenticate: (String) async throws -> Bool
    private let openStore: () async throws -> Database
    private var store: Database?
    private var generation = 0
    private var again: Set<Int> = []
    private var current: Study?
    private var writing = false
    private let key = "HeatLab.requireDeviceOwner"
    public var requiresUnlock: Bool { preferences.bool(forKey: key) }

    #if canImport(LocalAuthentication)
    public convenience init() {
        self.init(preferences: .standard, authenticate: { reason in
            let context = LAContext()
            return try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
        }, openStore: { try await Task.detached { try Database.open() }.value })
    }
    #endif

    init(preferences: UserDefaults, authenticate: @escaping (String) async throws -> Bool,
         openStore: @escaping () async throws -> Database) {
        self.preferences = preferences
        self.authenticate = authenticate
        self.openStore = openStore
    }

    #if SWIFT_PACKAGE
    package static func testing(_ preferences: UserDefaults, store: Database,
                                authenticate: @escaping (String) async throws -> Bool) -> StudyAPI {
        StudyAPI(preferences: preferences, authenticate: authenticate, openStore: { store })
    }
    #endif

    public func lock() {
        generation += 1
        store = nil
        current = nil
        again.removeAll()
    }

    public func start() async throws -> Study {
        let ticket = generation
        if requiresUnlock {
            try await verify("Unlock your HeatLab study progress.")
        }
        let database = try await openStore()
        let result = try await database.study(.load)
        guard generation == ticket else { throw StudyError.locked }
        current = result
        again.removeAll()
        store = database
        return result
    }

    private func verify(_ reason: String) async throws {
        let ticket = generation
        guard try await authenticate(reason) else { throw StudyError.cancelled }
        guard generation == ticket else { throw StudyError.locked }
    }

    public func setAppLock(_ enabled: Bool) async throws {
        guard store != nil else { throw StudyError.locked }
        try await verify(enabled ? "Enable the HeatLab app lock." : "Turn off the HeatLab app lock.")
        preferences.set(enabled, forKey: key)
    }

    /// Saves a graded test correction for a problem in the notebook and returns the refreshed snapshot.
    public func saveCorrection(problem index: Int, response: String, verdict: String, feedback: String) async throws -> Study {
        guard let store, let current else { throw StudyError.locked }
        guard !writing else { throw StudyError.conflict }
        writing = true
        defer { writing = false }
        guard current.mistakes.contains(index), !response.isEmpty, !feedback.isEmpty,
              ["correct", "partial", "incorrect"].contains(verdict) else { throw StudyError.invalidRequest }
        let ticket = generation
        try await store.recordCorrection(problem: index, response: response, verdict: verdict, feedback: feedback)
        let result = try await store.study(.load)
        guard generation == ticket else { throw StudyError.locked }
        self.current = result
        return result
    }

    public func perform(_ action: Action, day: String) async throws -> Study {
        guard let store, let current else { throw StudyError.locked }
        guard !writing else { throw StudyError.conflict }
        writing = true
        defer { writing = false }
        if case let .rate(index, _) = action {
            guard current.cards.contains(index) || again.contains(index) else {
                throw StudyError.invalidRequest
            }
        }
        let ticket = generation
        if case .reset = action {
            try await verify("Confirm deletion of all your HeatLab progress.")
        }
        let result = try await store.study(action, expectedDay: day)
        guard generation == ticket else { throw StudyError.locked }
        if result.day != current.day { again.removeAll() }
        switch action {
        case .reset: again.removeAll()
        case let .rate(index, rating):
            if rating == 0 && current.cards.contains(index) { again.insert(index) }
            else { again.remove(index) }
        default: break
        }
        self.current = result
        return result
    }
}
