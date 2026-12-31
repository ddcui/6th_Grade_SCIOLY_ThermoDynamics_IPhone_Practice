import Foundation

public enum ProfileError: Error, Equatable {
    case emptyName, nameTooLong, gradeOutOfRange
}

/// The learner's name and grade. It is stored on this device, separate from study progress.
public struct LearnerProfile: Codable, Equatable, Sendable {
    public static let nameLimit = 30
    public static let grades = 4...12
    public static let defaultGrade = 6
    public static let key = "HeatLab.profile"

    public let name: String
    public let grade: Int

    public init(name: String, grade: Int) throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ProfileError.emptyName }
        guard trimmed.count <= Self.nameLimit else { throw ProfileError.nameTooLong }
        guard Self.grades.contains(grade) else { throw ProfileError.gradeOutOfRange }
        self.name = trimmed
        self.grade = grade
    }

    private enum CodingKeys: String, CodingKey { case name, grade }

    /// Decoding uses the same rules as input, so invalid stored data never produces a profile.
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(name: values.decode(String.self, forKey: .name), grade: values.decode(Int.self, forKey: .grade))
    }

    /// Returns the saved profile, or nil when none exists or the stored value is invalid.
    public static func load(from defaults: UserDefaults = .standard) -> LearnerProfile? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(LearnerProfile.self, from: data)
    }

    public func save(to defaults: UserDefaults = .standard) throws {
        defaults.set(try JSONEncoder().encode(self), forKey: Self.key)
    }
}
