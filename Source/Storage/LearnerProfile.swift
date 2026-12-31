import Foundation

public enum ProfileError: Error, Equatable {
    case emptyName, nameTooLong, gradeOutOfRange
}

/// The learner's name, grade and avatar. It is stored on this device, separate from study progress.
public struct LearnerProfile: Codable, Equatable, Sendable {
    public static let nameLimit = 30
    public static let grades = 4...12
    public static let defaultGrade = 6
    /// SF Symbol names the learner can choose from. Unknown names load as the default.
    public static let avatars = ["atom", "flask.fill", "leaf.fill", "bolt.fill",
                                 "globe.americas.fill", "sun.max.fill", "moon.stars.fill", "star.fill"]
    public static let defaultAvatar = "atom"
    public static let key = "HeatLab.profile"

    public let name: String
    public let grade: Int
    public let avatar: String

    public init(name: String, grade: Int, avatar: String = LearnerProfile.defaultAvatar) throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ProfileError.emptyName }
        guard trimmed.count <= Self.nameLimit else { throw ProfileError.nameTooLong }
        guard Self.grades.contains(grade) else { throw ProfileError.gradeOutOfRange }
        self.name = trimmed
        self.grade = grade
        self.avatar = Self.avatars.contains(avatar) ? avatar : Self.defaultAvatar
    }

    private enum CodingKeys: String, CodingKey { case name, grade, avatar }

    /// Decoding uses the same rules as input, so invalid stored data never produces a profile.
    /// Profiles saved before avatars existed load with the default avatar.
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(name: values.decode(String.self, forKey: .name),
                      grade: values.decode(Int.self, forKey: .grade),
                      avatar: values.decodeIfPresent(String.self, forKey: .avatar) ?? Self.defaultAvatar)
    }

    /// Returns the saved profile, or nil when none exists or the stored value is invalid.
    public static func load(from defaults: UserDefaults = .standard) -> LearnerProfile? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(LearnerProfile.self, from: data)
    }

    public func save(to defaults: UserDefaults = .standard) throws {
        defaults.set(try JSONEncoder().encode(self), forKey: Self.key)
    }

    /// Time-of-day greeting for the learner's name: morning before noon, afternoon before 5 p.m., evening after.
    public func greeting(at date: Date, calendar: Calendar = .current) -> String {
        switch calendar.component(.hour, from: date) {
        case 5..<12: "Good morning"
        case 12..<17: "Good afternoon"
        default: "Good evening"
        }
    }
}
