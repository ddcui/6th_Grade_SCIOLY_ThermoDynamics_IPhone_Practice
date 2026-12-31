import Foundation

public enum ProfileError: Error, Equatable {
    case emptyName, nameTooLong, gradeOutOfRange, invalidDivision, goalOutOfRange, teamNameTooLong, tooManyFavorites
}

/// The learner's profile. It is stored on this device, separate from study progress.
public struct LearnerProfile: Codable, Equatable, Sendable {
    public static let nameLimit = 30
    public static let teamNameLimit = 30
    public static let grades = 4...12
    public static let defaultGrade = 6
    /// SF Symbol names the learner can choose from. Unknown names load as the default.
    public static let avatars = ["atom", "flask.fill", "leaf.fill", "bolt.fill",
                                 "globe.americas.fill", "sun.max.fill", "moon.stars.fill", "star.fill"]
    public static let defaultAvatar = "atom"
    public static let divisions = ["B", "C"]
    public static let defaultDivision = "B"
    /// Daily study goals in minutes. The app shows the goal as a target; it does not time sessions.
    public static let goals = Array(stride(from: 10, through: 60, by: 5))
    public static let defaultGoal = 20
    public static let favoriteLimit = 5
    public static let key = "HeatLab.profile"

    public let name: String
    public let grade: Int
    public let avatar: String
    public let division: String
    public let goalMinutes: Int
    /// Start of the competition day, or nil when no date is set.
    public let competitionDate: Date?
    public let teamName: String?
    /// Event names in the order the learner chose them, without duplicates.
    public let favorites: [String]

    public init(name: String, grade: Int, avatar: String = LearnerProfile.defaultAvatar,
                division: String = LearnerProfile.defaultDivision, goalMinutes: Int = LearnerProfile.defaultGoal,
                competitionDate: Date? = nil, teamName: String? = nil, favorites: [String] = []) throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ProfileError.emptyName }
        guard trimmed.count <= Self.nameLimit else { throw ProfileError.nameTooLong }
        guard Self.grades.contains(grade) else { throw ProfileError.gradeOutOfRange }
        guard Self.divisions.contains(division) else { throw ProfileError.invalidDivision }
        guard Self.goals.contains(goalMinutes) else { throw ProfileError.goalOutOfRange }

        let team = teamName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard team.count <= Self.teamNameLimit else { throw ProfileError.teamNameTooLong }

        var chosen: [String] = []
        for event in favorites.map({ $0.trimmingCharacters(in: .whitespacesAndNewlines) }) where !event.isEmpty {
            if !chosen.contains(event) { chosen.append(event) }
        }
        guard chosen.count <= Self.favoriteLimit else { throw ProfileError.tooManyFavorites }

        self.name = trimmed
        self.grade = grade
        self.avatar = Self.avatars.contains(avatar) ? avatar : Self.defaultAvatar
        self.division = division
        self.goalMinutes = goalMinutes
        self.competitionDate = competitionDate.map { Calendar.current.startOfDay(for: $0) }
        self.teamName = team.isEmpty ? nil : team
        self.favorites = chosen
    }

    private enum CodingKeys: String, CodingKey {
        case name, grade, avatar, division, goalMinutes, competitionDate, teamName, favorites
    }

    /// Decoding uses the same rules as input, so invalid stored data never produces a profile.
    /// Fields added in later phases fall back to their defaults, so older saved profiles still load.
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(name: values.decode(String.self, forKey: .name),
                      grade: values.decode(Int.self, forKey: .grade),
                      avatar: values.decodeIfPresent(String.self, forKey: .avatar) ?? Self.defaultAvatar,
                      division: values.decodeIfPresent(String.self, forKey: .division) ?? Self.defaultDivision,
                      goalMinutes: values.decodeIfPresent(Int.self, forKey: .goalMinutes) ?? Self.defaultGoal,
                      competitionDate: values.decodeIfPresent(Date.self, forKey: .competitionDate),
                      teamName: values.decodeIfPresent(String.self, forKey: .teamName),
                      favorites: values.decodeIfPresent([String].self, forKey: .favorites) ?? [])
    }

    /// Returns the profile stored in `data`, or nil when the data is missing or invalid.
    public static func decode(_ data: Data) -> LearnerProfile? {
        try? JSONDecoder().decode(LearnerProfile.self, from: data)
    }

    public func encoded() throws -> Data {
        try JSONEncoder().encode(self)
    }

    /// The profile saved in UserDefaults before each learner had a folder. Used only to move it
    /// into the first learner's folder.
    public static func legacy(from defaults: UserDefaults) -> LearnerProfile? {
        defaults.data(forKey: key).flatMap(decode)
    }

    /// Time-of-day greeting for the learner's name: morning before noon, afternoon before 5 p.m., evening after.
    public func greeting(at date: Date, calendar: Calendar = .current) -> String {
        switch calendar.component(.hour, from: date) {
        case 5..<12: "Good morning"
        case 12..<17: "Good afternoon"
        default: "Good evening"
        }
    }

    /// Whole calendar days from `date` to the competition. Zero is today and negative values are past dates.
    public func daysUntilCompetition(from date: Date, calendar: Calendar = .current) -> Int? {
        guard let competitionDate else { return nil }
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: competitionDate).day
    }
}
