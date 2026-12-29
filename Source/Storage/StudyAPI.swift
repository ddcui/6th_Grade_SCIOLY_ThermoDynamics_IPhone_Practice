import Foundation
#if canImport(LocalAuthentication)
import LocalAuthentication
#endif

public enum StudyError: Error {
    case locked, cancelled, invalidRequest, conflict, staleDay
}

public struct StudyNote: Identifiable, Codable, Equatable, Sendable {
    public struct Style: Codable, Equatable, Sendable {
        // UITextView selections use UTF-16 offsets.
        public let range: NSRange
        public let bold, italic, underline: Bool

        public init(range: NSRange, bold: Bool, italic: Bool, underline: Bool) {
            self.range = range
            self.bold = bold
            self.italic = italic
            self.underline = underline
        }
    }

    public let id: UUID
    public var title: String
    public var text: String
    public var styles: [Style]

    public init(id: UUID = UUID(), title: String = "", text: String = "", styles: [Style] = []) {
        self.id = id
        self.title = title
        self.text = text
        self.styles = styles
    }

    public var displayTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Untitled note" : trimmed
    }

    public func matches(_ search: String) -> Bool {
        search.isEmpty || displayTitle.localizedStandardContains(search) || text.localizedStandardContains(search)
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
    public convenience init(topic: Topic = .thermodynamics) {
        self.init(preferences: .standard, authenticate: { reason in
            let context = LAContext()
            return try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
        }, openStore: { try await Task.detached { try Database.open(topic: topic) }.value })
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

    public func notes() async throws -> [StudyNote] {
        guard let store else { throw StudyError.locked }
        let ticket = generation
        let notes = try await store.notes()
        guard generation == ticket else { throw StudyError.locked }
        return notes
    }

    public func saveNote(_ note: StudyNote) async throws {
        guard let store else { throw StudyError.locked }
        guard note.styles.allSatisfy({ Range($0.range, in: note.text) != nil }) else {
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
            try await verify("Confirm deletion of all your HeatLab progress.")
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
