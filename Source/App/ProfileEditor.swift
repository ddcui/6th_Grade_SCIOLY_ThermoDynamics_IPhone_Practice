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

/// Creates or edits the learner's name, grade and avatar. Changes are saved only on this device.
struct ProfileEditor: View {
    let onSave: (LearnerProfile) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var grade: Int
    @State private var avatar: String
    @State private var failed = false

    private static let avatarNames: [String: String] = [
        "atom": "Atom", "flask.fill": "Flask", "leaf.fill": "Leaf", "bolt.fill": "Bolt",
        "globe.americas.fill": "Globe", "sun.max.fill": "Sun", "moon.stars.fill": "Moon", "star.fill": "Star",
    ]

    init(profile: LearnerProfile?, onSave: @escaping (LearnerProfile) -> Void) {
        self.onSave = onSave
        _name = State(initialValue: profile?.name ?? "")
        _grade = State(initialValue: profile?.grade ?? LearnerProfile.defaultGrade)
        _avatar = State(initialValue: profile?.avatar ?? LearnerProfile.defaultAvatar)
    }

    private var validation: ProfileError? {
        do {
            _ = try LearnerProfile(name: name, grade: grade, avatar: avatar)
            return nil
        } catch let error as ProfileError {
            return error
        } catch {
            return .emptyName
        }
    }

    private var hint: String? {
        switch validation {
        case .emptyName?: "Enter a name."
        case .nameTooLong?: "Use \(LearnerProfile.nameLimit) characters or fewer."
        case .gradeOutOfRange?, nil: nil
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name)
                        .textContentType(.givenName)
                        .submitLabel(.done)
                        .accessibilityHint("Up to \(LearnerProfile.nameLimit) characters")
                    Picker("Grade", selection: $grade) {
                        ForEach(Array(LearnerProfile.grades), id: \.self) { Text("Grade \($0)").tag($0) }
                    }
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
            let profile = try LearnerProfile(name: name, grade: grade, avatar: avatar)
            try profile.save()
            onSave(profile)
            dismiss()
        } catch {
            failed = true
        }
    }
}
