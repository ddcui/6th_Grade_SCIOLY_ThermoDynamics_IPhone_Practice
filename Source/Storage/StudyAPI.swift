import Foundation
#if canImport(LocalAuthentication)
import LocalAuthentication
#endif

public enum StudyError: Error {
    case locked, cancelled, invalidRequest, conflict, staleDay, unknownLearner
}

/// A note's text and formatting. Notes are stored as JSON, so fields added later decode as defaults
/// when an older note is read.
public struct StudyNote: Identifiable, Codable, Equatable, Sendable {
    public struct Style: Codable, Equatable, Sendable {
        // UITextView selections use UTF-16 offsets.
        public let range: NSRange
        public let bold, italic, underline: Bool
        public let strike: Bool

        public init(range: NSRange, bold: Bool, italic: Bool, underline: Bool, strike: Bool = false) {
            self.range = range
            self.bold = bold
            self.italic = italic
            self.underline = underline
            self.strike = strike
        }

        public init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            range = try container.decode(NSRange.self, forKey: .range)
            bold = try container.decode(Bool.self, forKey: .bold)
            italic = try container.decode(Bool.self, forKey: .italic)
            underline = try container.decode(Bool.self, forKey: .underline)
            strike = try container.decodeIfPresent(Bool.self, forKey: .strike) ?? false
        }
    }

    /// The kind of a paragraph. Paragraphs without a block are normal text.
    public struct Block: Codable, Equatable, Sendable {
        public enum Kind: String, Codable, Sendable {
            case heading1, heading2, bullet, numbered
        }

        // The range covers the whole paragraph, including its line break.
        public let range: NSRange
        public let kind: Kind

        public init(range: NSRange, kind: Kind) {
            self.range = range
            self.kind = kind
        }
    }

    public let id: UUID
    public var title: String
    public var text: String
    public var styles: [Style]
    public var blocks: [Block]

    public init(id: UUID = UUID(), title: String = "", text: String = "", styles: [Style] = [], blocks: [Block] = []) {
        self.id = id
        self.title = title
        self.text = text
        self.styles = styles
        self.blocks = blocks
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        text = try container.decode(String.self, forKey: .text)
        styles = try container.decodeIfPresent([Style].self, forKey: .styles) ?? []
        blocks = try container.decodeIfPresent([Block].self, forKey: .blocks) ?? []
    }

    public var displayTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Untitled note" : trimmed
    }

    public var wordCount: Int {
        text.split(whereSeparator: { $0.isWhitespace }).count
    }

    public func matches(_ search: String) -> Bool {
        search.isEmpty || displayTitle.localizedStandardContains(search) || text.localizedStandardContains(search)
    }
}

/// A profile on this device. Its progress, profile details and topic choices stay in its own folder.
public struct Learner: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

/// Keeps the profile list in learners.json. Each profile has a folder with profile.json and one SQLite
/// file per event. Division and My topics are stored in UserDefaults under keys that include the profile ID.
public struct LearnerRegistry {
    public let folder: URL
    let defaults: UserDefaults

    public init(folder: URL, defaults: UserDefaults = .standard) {
        self.folder = folder
        self.defaults = defaults
    }

    public static func standard(defaults: UserDefaults = .standard) throws -> LearnerRegistry {
        let base = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                               appropriateFor: nil, create: true)
        let folder = base.appendingPathComponent("HeatLab", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        #if os(iOS)
        try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: folder.path)
        #endif
        return LearnerRegistry(folder: folder, defaults: defaults)
    }

    /// The registry for the app's folder. If that folder cannot be created, every path below fails and study actions report an error.
    public static func appDefault() -> LearnerRegistry {
        (try? standard()) ?? LearnerRegistry(folder: URL(fileURLWithPath: "/dev/null/HeatLab"))
    }

    public static func divisionKey(_ learner: String) -> String { "HeatLab.division.\(learner)" }
    public static func myTopicsKey(_ learner: String) -> String { "HeatLab.myTopics.\(learner)" }

    public func all() throws -> [Learner] {
        let manifest = folder.appendingPathComponent("learners.json")
        if FileManager.default.fileExists(atPath: manifest.path) {
            return try JSONDecoder().decode([Learner].self, from: Data(contentsOf: manifest))
        }
        // Installs from before profiles kept each event's database at the top of this folder, and kept the
        // profile and My topics in UserDefaults. Move them all into a "Main profile".
        let databases = legacyDatabaseFiles()
        let legacy = LearnerProfile.legacy(from: defaults)
        let legacyDivision = defaults.string(forKey: "HeatLab.division")
        let legacyTopics = defaults.string(forKey: "HeatLab.myTopics")
        guard !databases.isEmpty || legacy != nil || legacyTopics != nil else { return [] }

        let learner = Learner(id: UUID().uuidString, name: legacy?.name ?? "Main profile")
        try makeDirectory(for: learner.id)
        for name in databases {
            try FileManager.default.moveItem(at: folder.appendingPathComponent(name),
                                             to: directory(for: learner.id).appendingPathComponent(name))
        }
        if let legacy { try writeProfile(legacy, for: learner.id) }
        if let legacyDivision { defaults.set(legacyDivision, forKey: Self.divisionKey(learner.id)) }
        if let legacyTopics { defaults.set(legacyTopics, forKey: Self.myTopicsKey(learner.id)) }
        try writeList([learner])
        defaults.removeObject(forKey: LearnerProfile.key)
        defaults.removeObject(forKey: "HeatLab.division")
        defaults.removeObject(forKey: "HeatLab.myTopics")
        return [learner]
    }

    /// Creates a profile and its folder. Each event's database is created the first time that event is studied.
    public func create(_ profile: LearnerProfile) throws -> Learner {
        let learner = Learner(id: UUID().uuidString, name: profile.name)
        let existing = try all()
        try writeProfile(profile, for: learner.id)
        try writeList(existing + [learner])
        return learner
    }

    /// The learner's saved profile, or nil when none is stored or the stored data is invalid.
    public func profile(for id: String) -> LearnerProfile? {
        guard let data = try? Data(contentsOf: directory(for: id).appendingPathComponent("profile.json")) else {
            return nil
        }
        return LearnerProfile.decode(data)
    }

    public func saveProfile(_ profile: LearnerProfile, for id: String) throws {
        var list = try all()
        guard let index = list.firstIndex(where: { $0.id == id }) else { throw StudyError.unknownLearner }
        try writeProfile(profile, for: id)
        list[index] = Learner(id: id, name: profile.name)
        try writeList(list)
    }

    public func remove(_ id: String) throws {
        let list = try all()
        guard list.contains(where: { $0.id == id }) else { throw StudyError.unknownLearner }
        // Update the list first, so a failed file deletion never leaves a profile that cannot be listed.
        try writeList(list.filter { $0.id != id })
        try? FileManager.default.removeItem(at: directory(for: id))
        for key in [Self.divisionKey(id), Self.myTopicsKey(id)] { defaults.removeObject(forKey: key) }
        forgetRecent(id)
    }

    /// The folder that holds one profile's event databases.
    public func profileFolder(_ id: String) -> URL { directory(for: id) }

    public func databasePath(_ id: String, topic: Topic) -> String {
        directory(for: id).appendingPathComponent(topic.databaseName).path
    }

    private func legacyDatabaseFiles() -> [String] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.filter { $0.hasSuffix(".sqlite") || $0.hasSuffix(".sqlite-wal") || $0.hasSuffix(".sqlite-shm") }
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

    private func writeProfile(_ profile: LearnerProfile, for id: String) throws {
        try makeDirectory(for: id)
        try profile.encoded().write(to: directory(for: id).appendingPathComponent("profile.json"), options: .atomic)
    }

    private func writeList(_ list: [Learner]) throws {
        try JSONEncoder().encode(list).write(to: folder.appendingPathComponent("learners.json"), options: .atomic)
    }
}

@MainActor
public final class StudyAPI {
    private let preferences: UserDefaults
    private let authenticate: (String) async throws -> Bool
    private let openStore: () async throws -> Database
    private var store: Database?
    private var generation = 0
    private var again: [String] = []
    private var current: Study?
    private var writing = false
    private let key = "HeatLab.requireDeviceOwner"
    public var requiresUnlock: Bool { preferences.bool(forKey: key) }

    #if canImport(LocalAuthentication)
    /// Opens one event's database for one profile. Other profiles' files are never opened.
    public convenience init(topic: Topic = .thermodynamics, learner: Learner) {
        let path = LearnerRegistry.appDefault().databasePath(learner.id, topic: topic)
        self.init(preferences: .standard, authenticate: { reason in
            try await Self.authenticateDeviceOwner(reason)
        }, openStore: { try await Task.detached { try Database(path: path, topic: topic) }.value })
    }

    /// Asks for the device owner's passcode or biometrics. Used by app lock, profile deletion and progress reset.
    public static func authenticateDeviceOwner(_ reason: String) async throws -> Bool {
        try await LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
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

    package static func testing(_ preferences: UserDefaults, registry: LearnerRegistry, learner: Learner,
                                topic: Topic = .thermodynamics,
                                authenticate: @escaping (String) async throws -> Bool) -> StudyAPI {
        let path = registry.databasePath(learner.id, topic: topic)
        return StudyAPI(preferences: preferences, authenticate: authenticate,
                        openStore: { try Database.testing(path, topic: topic) })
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

    public func notes() async throws -> [StudyNote] {
        guard let store else { throw StudyError.locked }
        let ticket = generation
        let notes = try await store.notes()
        guard generation == ticket else { throw StudyError.locked }
        return notes
    }

    public func saveNote(_ note: StudyNote) async throws {
        guard let store else { throw StudyError.locked }
        guard note.styles.allSatisfy({ Range($0.range, in: note.text) != nil }),
              note.blocks.allSatisfy({ Range($0.range, in: note.text) != nil }) else {
            throw StudyError.invalidRequest
        }
        try await store.saveNote(note)
    }

    public func deleteNote(_ id: UUID) async throws {
        guard let store else { throw StudyError.locked }
        try await store.deleteNote(id)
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
            try await verify("Confirm deletion of this profile’s HeatLab progress.")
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

/// Recent sign-ins, most recent first. The picker and quick switch list recently used profiles first.
extension LearnerRegistry {
    static let recentKey = "HeatLab.recentLearners"
    public static let recentLimit = 5

    public func recentIDs() -> [String] {
        defaults.stringArray(forKey: Self.recentKey) ?? []
    }

    public func recordSignIn(_ id: String) {
        var ids = recentIDs().filter { $0 != id }
        ids.insert(id, at: 0)
        defaults.set(Array(ids.prefix(Self.recentLimit)), forKey: Self.recentKey)
    }

    public func forgetRecent(_ id: String) {
        defaults.set(recentIDs().filter { $0 != id }, forKey: Self.recentKey)
    }

    /// Most recently used first. Profiles never signed in keep their list order after the recent ones.
    public func ordered(_ learners: [Learner]) -> [Learner] {
        let ranks = Dictionary(recentIDs().enumerated().map { ($0.element, $0.offset) }, uniquingKeysWith: { first, _ in first })
        return learners.enumerated().sorted { lhs, rhs in
            let left = ranks[lhs.element.id] ?? Int.max
            let right = ranks[rhs.element.id] ?? Int.max
            return left == right ? lhs.offset < rhs.offset : left < right
        }.map(\.element)
    }
}
