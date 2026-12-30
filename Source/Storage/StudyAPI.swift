import Foundation
#if canImport(LocalAuthentication)
import LocalAuthentication
#endif

public enum StudyError: Error {
    case locked, cancelled, invalidRequest, conflict, staleDay, signedOut, unknownLearner
}

/// A profile on this device. Each profile keeps its own database file.
public struct Learner: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

/// Stores the profile list in learners.json and one study database per profile.
public struct LearnerRegistry: Sendable {
    public let folder: URL

    public init(folder: URL) {
        self.folder = folder
    }

    public static func standard() throws -> LearnerRegistry {
        let base = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                               appropriateFor: nil, create: true)
        let folder = base.appendingPathComponent("HeatLab", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        #if os(iOS)
        try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: folder.path)
        #endif
        return LearnerRegistry(folder: folder)
    }

    public func all() throws -> [Learner] {
        let manifest = folder.appendingPathComponent("learners.json")
        if FileManager.default.fileExists(atPath: manifest.path) {
            return try JSONDecoder().decode([Learner].self, from: Data(contentsOf: manifest))
        }
        // Installs from before profiles kept one database at study.sqlite. Move it into a profile.
        guard FileManager.default.fileExists(atPath: folder.appendingPathComponent("study.sqlite").path) else {
            return []
        }
        let learner = Learner(id: UUID().uuidString, name: "Main profile")
        try makeDirectory(for: learner.id)
        for suffix in ["", "-wal", "-shm"] {
            let source = folder.appendingPathComponent("study.sqlite" + suffix)
            guard FileManager.default.fileExists(atPath: source.path) else { continue }
            try FileManager.default.moveItem(at: source, to: URL(fileURLWithPath: databasePath(learner.id) + suffix))
        }
        try write([learner])
        return [learner]
    }

    public func create(named name: String) throws -> Learner {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 40 else { throw StudyError.invalidRequest }
        let learner = Learner(id: UUID().uuidString, name: trimmed)
        let existing = try all()
        try makeDirectory(for: learner.id)
        try write(existing + [learner])
        return learner
    }

    public func remove(_ id: String) throws {
        let list = try all()
        guard list.contains(where: { $0.id == id }) else { throw StudyError.unknownLearner }
        // Update the list first, so a failed file deletion never leaves a profile that cannot be listed.
        try write(list.filter { $0.id != id })
        try? FileManager.default.removeItem(at: directory(for: id))
    }

    public func databasePath(_ id: String) -> String {
        directory(for: id).appendingPathComponent("study.sqlite").path
    }

    private func directory(for id: String) -> URL {
        folder.appendingPathComponent("learners", isDirectory: true).appendingPathComponent(id, isDirectory: true)
    }

    private func makeDirectory(for id: String) throws {
        let url = directory(for: id)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        #if os(iOS)
        try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: url.path)
        #endif
    }

    private func write(_ list: [Learner]) throws {
        try JSONEncoder().encode(list).write(to: folder.appendingPathComponent("learners.json"), options: .atomic)
    }
}

@MainActor
public final class StudyAPI {
    private let preferences: UserDefaults
    private let registry: LearnerRegistry
    private let authenticate: (String) async throws -> Bool
    private let openStore: (String) async throws -> Database
    private var store: Database?
    private var generation = 0
    private var again: [String] = []
    private var current: Study?
    private var writing = false
    private let key = "HeatLab.requireDeviceOwner"
    public private(set) var learners: [Learner] = []
    /// The profile that is signed in. Locking keeps it, so unlocking resumes the same profile.
    public private(set) var activeLearner: Learner?
    public var requiresUnlock: Bool { preferences.bool(forKey: key) }

    #if canImport(LocalAuthentication)
    public convenience init() {
        // If the App Support folder cannot be created, the paths below do not exist, so every study action fails.
        let registry = (try? LearnerRegistry.standard())
            ?? LearnerRegistry(folder: URL(fileURLWithPath: "/dev/null/HeatLab"))
        self.init(preferences: .standard, registry: registry, authenticate: { reason in
            let context = LAContext()
            return try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
        }, openStore: { path in try await Task.detached { try Database(path: path) }.value })
    }
    #endif

    init(preferences: UserDefaults, registry: LearnerRegistry,
         authenticate: @escaping (String) async throws -> Bool,
         openStore: @escaping (String) async throws -> Database) {
        self.preferences = preferences
        self.registry = registry
        self.authenticate = authenticate
        self.openStore = openStore
        learners = (try? registry.all()) ?? []
    }

    #if SWIFT_PACKAGE
    package static func testing(_ preferences: UserDefaults, registry: LearnerRegistry,
                                authenticate: @escaping (String) async throws -> Bool) -> StudyAPI {
        StudyAPI(preferences: preferences, registry: registry, authenticate: authenticate,
                 openStore: { path in try Database.testing(path) })
    }
    #endif

    public func createLearner(named name: String) throws -> Learner {
        let learner = try registry.create(named: name)
        learners = try registry.all()
        return learner
    }

    /// Opens a profile. Device authentication is required when app lock is on.
    public func signIn(_ learner: Learner) async throws -> Study {
        guard learners.contains(where: { $0.id == learner.id }) else { throw StudyError.unknownLearner }
        lock()
        activeLearner = nil
        let ticket = generation
        if requiresUnlock {
            try await verify("Sign in to HeatLab as \(learner.name).")
        }
        activeLearner = learner
        return try await open(learner, ticket: ticket)
    }

    /// Ends the session and returns to the profile list.
    public func signOut() {
        lock()
        activeLearner = nil
    }

    /// Deleting a profile always requires device authentication, because it removes that profile's progress.
    public func deleteLearner(_ learner: Learner) async throws {
        guard learners.contains(where: { $0.id == learner.id }) else { throw StudyError.unknownLearner }
        try await verify("Confirm deletion of the \(learner.name) profile and its progress.")
        if activeLearner?.id == learner.id { signOut() }
        try registry.remove(learner.id)
        learners = try registry.all()
    }

    public func lock() {
        generation += 1
        store = nil
        current = nil
        again.removeAll()
    }

    public func start() async throws -> Study {
        guard let learner = activeLearner else { throw StudyError.signedOut }
        let ticket = generation
        if requiresUnlock {
            try await verify("Unlock your HeatLab study progress.")
        }
        return try await open(learner, ticket: ticket)
    }

    private func open(_ learner: Learner, ticket: Int) async throws -> Study {
        let database = try await openStore(registry.databasePath(learner.id))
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

    public func perform(_ action: Action, day: String) async throws -> Study {
        guard let store, let current else { throw StudyError.locked }
        guard !writing else { throw StudyError.conflict }
        writing = true
        defer { writing = false }
        if case let .rate(index, _) = action {
            guard current.cards.contains(index) else {
                throw StudyError.invalidRequest
            }
        }
        let ticket = generation
        if case .reset = action {
            try await verify("Confirm deletion of this profile's HeatLab progress.")
        }
        var result = try await store.study(action, expectedDay: day)
        guard generation == ticket else { throw StudyError.locked }
        if result.day != current.day { again.removeAll() }
        switch action {
        case .reset: again.removeAll()
        case let .rate(index, rating):
            if again.contains(index) { again.removeAll { $0 == index } }
            else if rating == 0 { again.append(index) }
        default: break
        }
        result.cards.append(contentsOf: again)
        self.current = result
        return result
    }
}
