import SwiftUI

/// Creates or edits the learner's name and grade. Changes are saved only on this device.
struct ProfileEditor: View {
    let onSave: (LearnerProfile) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var grade: Int
    @State private var failed = false

    init(profile: LearnerProfile?, onSave: @escaping (LearnerProfile) -> Void) {
        self.onSave = onSave
        _name = State(initialValue: profile?.name ?? "")
        _grade = State(initialValue: profile?.grade ?? LearnerProfile.defaultGrade)
    }

    private var validation: ProfileError? {
        do {
            _ = try LearnerProfile(name: name, grade: grade)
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
                } footer: {
                    VStack(alignment: .leading, spacing: 6) {
                        if let hint { Text(hint).foregroundStyle(.red) }
                        Text("Stored only on this device. It is not sent to the AI tutor or added to your notes.")
                    }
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
            let profile = try LearnerProfile(name: name, grade: grade)
            try profile.save()
            onSave(profile)
            dismiss()
        } catch {
            failed = true
        }
    }
}
