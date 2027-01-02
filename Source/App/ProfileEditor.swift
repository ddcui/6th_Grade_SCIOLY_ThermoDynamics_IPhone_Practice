import SwiftUI

/// The learner's avatar symbol inside a tinted circle. Used on the title page and Today.
struct ProfileAvatar: View {
    let symbol: String
    let tint: Color
    var size: CGFloat = 44

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.46, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(tint.gradient, in: Circle())
            .accessibilityHidden(true)
    }
}

/// Creates or edits the learner's profile. Changes are saved only on this device.
struct ProfileEditor: View {
    let onSave: (LearnerProfile) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var grade: Int
    @State private var avatar: String
    @State private var division: String
    @State private var goal: Int
    @State private var hasDate: Bool
    @State private var date: Date
    @State private var team: String
    @State private var favorites: [String]
    @State private var failed = false

    private static let avatarNames: [String: String] = [
        "atom": "Atom", "flask.fill": "Flask", "leaf.fill": "Leaf", "bolt.fill": "Bolt",
        "globe.americas.fill": "Globe", "sun.max.fill": "Sun", "moon.stars.fill": "Moon", "star.fill": "Star",
    ]
    private static let events = Event.groups.flatMap(\.events).sorted { $0.name < $1.name }

    init(profile: LearnerProfile?, onSave: @escaping (LearnerProfile) -> Void) {
        self.onSave = onSave
        _name = State(initialValue: profile?.name ?? "")
        _grade = State(initialValue: profile?.grade ?? LearnerProfile.defaultGrade)
        _avatar = State(initialValue: profile?.avatar ?? LearnerProfile.defaultAvatar)
        _division = State(initialValue: profile?.division ?? LearnerProfile.defaultDivision)
        _goal = State(initialValue: profile?.goalMinutes ?? LearnerProfile.defaultGoal)
        _hasDate = State(initialValue: profile?.competitionDate != nil)
        _date = State(initialValue: profile?.competitionDate
                      ?? Calendar.current.date(byAdding: .day, value: 30, to: Date()) ?? Date())
        _team = State(initialValue: profile?.teamName ?? "")
        _favorites = State(initialValue: profile?.favorites ?? [])
    }

    private var draft: Result<LearnerProfile, Error> {
        Result {
            try LearnerProfile(name: name, grade: grade, avatar: avatar, division: division, goalMinutes: goal,
                               competitionDate: hasDate ? date : nil, teamName: team, favorites: favorites)
        }
    }

    private var validation: ProfileError? {
        if case let .failure(error) = draft { return error as? ProfileError ?? .emptyName }
        return nil
    }

    private var hint: String? {
        switch validation {
        case .emptyName?: "Enter a name."
        case .nameTooLong?: "Use \(LearnerProfile.nameLimit) characters or fewer for the name."
        case .teamNameTooLong?: "Use \(LearnerProfile.teamNameLimit) characters or fewer for the team name."
        case .tooManyFavorites?: "Choose up to \(LearnerProfile.favoriteLimit) favorite events."
        case .gradeOutOfRange?, .invalidDivision?, .goalOutOfRange?, nil: nil
        }
    }

    private func isFavorite(_ event: Event) -> Bool { favorites.contains(event.name) }

    private func toggleFavorite(_ event: Event) {
        if let index = favorites.firstIndex(of: event.name) {
            favorites.remove(at: index)
        } else if favorites.count < LearnerProfile.favoriteLimit {
            favorites.append(event.name)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Learner") {
                    TextField("Name", text: $name)
                        .textContentType(.givenName)
                        .submitLabel(.done)
                        .accessibilityHint("Up to \(LearnerProfile.nameLimit) characters")
                    Picker("Grade", selection: $grade) {
                        ForEach(Array(LearnerProfile.grades), id: \.self) { Text("Grade \($0)").tag($0) }
                    }
                    TextField("Team name (optional)", text: $team)
                        .submitLabel(.done)
                }
                Section("Avatar") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) {
                        ForEach(LearnerProfile.avatars, id: \.self) { symbol in
                            Button { avatar = symbol } label: {
                                Image(systemName: symbol)
                                    .font(.title2)
                                    .frame(maxWidth: .infinity, minHeight: 52)
                                    .foregroundStyle(avatar == symbol ? .white : .primary)
                                    .background(avatar == symbol ? Color.accentColor : Color.secondary.opacity(0.12),
                                                in: RoundedRectangle(cornerRadius: 12))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Self.avatarNames[symbol] ?? symbol)
                            .accessibilityAddTraits(avatar == symbol ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 4)
                }
                Section {
                    Picker("Division", selection: $division) {
                        Text("B · Middle school").tag("B")
                        Text("C · High school").tag("C")
                    }
                    Picker("Daily goal", selection: $goal) {
                        ForEach(LearnerProfile.goals, id: \.self) { Text("\($0) minutes").tag($0) }
                    }
                    Toggle("Competition date", isOn: $hasDate)
                    if hasDate {
                        DatePicker("Competition day", selection: $date, displayedComponents: .date)
                    }
                } header: {
                    Text("Competition")
                } footer: {
                    Text("The goal is a target for the day. HeatLab counts finished tasks, not time spent.")
                }
                Section {
                    ForEach(Self.events) { event in
                        Toggle(isOn: Binding(get: { isFavorite(event) }, set: { _ in toggleFavorite(event) })) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(event.name)
                                Text(event.division.map { "Division \($0)" } ?? "Divisions B and C")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .disabled(!isFavorite(event) && favorites.count >= LearnerProfile.favoriteLimit)
                    }
                } header: {
                    Text("Favorite events (\(favorites.count) of \(LearnerProfile.favoriteLimit))")
                } footer: {
                    Text("Favorites appear first in My topics and are added to it.")
                }
                Section {
                    Text("Stored only on this device. It is not sent to the AI tutor or added to your notes.")
                } footer: {
                    if let hint { Text(hint).foregroundStyle(.red) }
                }
                if failed {
                    Section { Text("Couldn’t save your profile. Please try again.").foregroundStyle(.red) }
                }
            }
            .navigationTitle("Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(validation != nil)
                }
            }
        }
    }

    private func save() {
        do {
            onSave(try draft.get())
            dismiss()
        } catch {
            failed = true
        }
    }
}

/// Lists the profiles on this device. Choosing one signs in to it. Each profile's progress is separate from the others.
/// A profile for pickers: the learner, plus its saved details when they can be read.
struct LearnerSummary: Identifiable {
    let learner: Learner
    let profile: LearnerProfile?
    var id: String { learner.id }
}

struct ProfilePicker: View {
    let summaries: [LearnerSummary]
    let currentID: String?
    let busy: Bool
    let message: String
    let onSignIn: (Learner) -> Void
    let onCreate: () -> Void
    let onDelete: (Learner) -> Void
    /// The folder holding one profile's event databases, used to read its badges.
    let profileFolder: (Learner) -> URL
    @State private var inspecting: LearnerSummary?
    private let amber = Color(red: 1, green: 0.68, blue: 0.32)

    private func details(_ profile: LearnerProfile?) -> String {
        guard let profile else { return "Details unavailable" }
        return "Grade \(profile.grade) · Division \(profile.division)"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Who is studying?").font(.largeTitle.bold())
                Text("Each profile keeps its own lessons, cards, scores, notes and topic choices.")
                    .foregroundStyle(.secondary)
                if !message.isEmpty {
                    Text(message).font(.footnote).foregroundStyle(.red)
                }
                ForEach(summaries) { summary in
                    let current = summary.learner.id == currentID
                    HStack(spacing: 12) {
                        Button { inspecting = summary } label: {
                            HStack(spacing: 14) {
                                ProfileAvatar(symbol: summary.profile?.avatar ?? LearnerProfile.defaultAvatar,
                                              tint: amber, size: 48)
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 8) {
                                        Text(summary.learner.name).font(.title3.weight(.semibold))
                                        if current {
                                            Text("Signed in")
                                                .font(.caption.weight(.semibold))
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 2)
                                                .background(Color.accentColor.opacity(0.15), in: Capsule())
                                        }
                                    }
                                    Text(details(summary.profile))
                                        .font(.subheadline).foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 8)
                                if current {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(Color.accentColor)
                                        .accessibilityHidden(true)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(busy)
                        .accessibilityLabel("\(summary.learner.name), \(details(summary.profile))\(current ? ", signed in" : "")")
                        .accessibilityHint("Shows this profile’s badges")
                        Button(role: .destructive) { onDelete(summary.learner) } label: {
                            Image(systemName: "trash")
                        }
                        .accessibilityLabel("Delete \(summary.learner.name)")
                        .disabled(busy)
                    }
                    .panel()
                }
                Button(action: onCreate) {
                    Label("Create profile", systemImage: "person.crop.circle.badge.plus")
                        .frame(maxWidth: .infinity)
                }
                .primaryAction()
                .disabled(busy)
            }
            .frame(maxWidth: 680)
            .padding()
            .frame(maxWidth: .infinity)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle("Profiles")
        .sheet(item: $inspecting) { summary in
            ProfileBadgesSheet(summary: summary, folder: profileFolder(summary.learner), busy: busy) {
                onSignIn(summary.learner)
            }
        }
    }
}
