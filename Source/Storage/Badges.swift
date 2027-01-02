import Foundation
import SQLite3

/// A badge a learner can earn. Each event database records the badges its own progress has earned.
/// Artwork lives in the app's asset catalog as `badge-<id>`.
public struct Badge: Sendable, Identifiable, Hashable {
    public enum Category: String, Sendable, CaseIterable {
        case units = "Units"
        case studyTime = "Study time"
        case streaks = "Streaks"
        case accuracy = "Accuracy"
        case practice = "Practice"
    }

    public let id: String
    public let name: String
    public let detail: String
    public let category: Category

    public var imageName: String { "badge-\(id)" }

    /// Every badge, in display order. Names are unique.
    public static let all: [Badge] = [
        Badge(id: "first-unit", name: "First Unit", detail: "Finish your first unit.", category: .units),
        Badge(id: "rising-scholar", name: "Rising Scholar", detail: "Finish three units.", category: .units),
        Badge(id: "halfway-hero", name: "Halfway Hero", detail: "Finish six units.", category: .units),
        Badge(id: "unit-master", name: "Unit Master", detail: "Finish all eleven thermodynamics units.", category: .units),
        Badge(id: "early-bird", name: "Early Bird", detail: "Finish a lesson before 8:00 AM.", category: .studyTime),
        Badge(id: "night-owl", name: "Night Owl", detail: "Answer a daily question at 9:00 PM or later.", category: .studyTime),
        Badge(id: "three-in-a-row", name: "Three in a Row", detail: "Finish lessons on three days in a row.", category: .streaks),
        Badge(id: "full-week", name: "Full Week", detail: "Finish lessons on seven days in a row.", category: .streaks),
        Badge(id: "sharp-shooter", name: "Sharp Shooter", detail: "Get all five daily questions right on the first try.", category: .accuracy),
        Badge(id: "mistake-mender", name: "Mistake Mender", detail: "Answer a missed question correctly on a retry.", category: .accuracy),
        Badge(id: "perfect-ten", name: "Perfect Ten", detail: "Score 10 of 10 on a weekly test.", category: .accuracy),
        Badge(id: "weekly-regular", name: "Weekly Regular", detail: "Submit three weekly tests.", category: .practice),
        Badge(id: "question-collector", name: "Question Collector", detail: "Answer 50 questions on the first try.", category: .practice),
        Badge(id: "extra-mile", name: "Extra Mile", detail: "Finish both extra practice questions in one day.", category: .practice),
    ]

    public static func named(_ id: String) -> Badge? { all.first { $0.id == id } }

    public init(id: String, name: String, detail: String, category: Category) {
        self.id = id
        self.name = name
        self.detail = detail
        self.category = category
    }
}

/// A badge earned by a learner, with the time it was first earned.
public struct EarnedBadge: Sendable, Identifiable, Hashable {
    public let id: String
    public let earnedAt: Date

    public init(id: String, earnedAt: Date) {
        self.id = id
        self.earnedAt = earnedAt
    }
}

/// Reads the badges of one profile without changing its files. It looks at every event database in the
/// profile's folder, so a badge counts once however many events earned it, using the earliest date.
public enum BadgeBook {
    public static func earned(in folder: URL) -> [EarnedBadge] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        var earliest: [String: Date] = [:]
        for name in names where name.hasSuffix(".sqlite") {
            for badge in read(folder.appendingPathComponent(name).path) {
                if let date = earliest[badge.id], date <= badge.earnedAt { continue }
                earliest[badge.id] = badge.earnedAt
            }
        }
        return earliest.map { EarnedBadge(id: $0.key, earnedAt: $0.value) }.sorted { $0.earnedAt < $1.earnedAt }
    }

    /// Reads one database without migrating it. A database from before badges, or one that cannot be read, has none.
    private static func read(_ path: String) -> [EarnedBadge] {
        var handle: OpaquePointer?
        guard sqlite3_open_v2(path, &handle, SQLITE_OPEN_READONLY, nil) == SQLITE_OK, let handle else {
            sqlite3_close(handle)
            return []
        }
        defer { sqlite3_close(handle) }
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(handle, "SELECT id, earned_at FROM badge", -1, &statement, nil) == SQLITE_OK else {
            return []
        }
        var result: [EarnedBadge] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let text = sqlite3_column_text(statement, 0) else { continue }
            let time = sqlite3_column_double(statement, 1)
            result.append(EarnedBadge(id: String(cString: text), earnedAt: Date(timeIntervalSince1970: time)))
        }
        return result
    }
}
