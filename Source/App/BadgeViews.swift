import SwiftUI

/// One badge: its artwork, name, how to earn it, and when it was earned. Locked badges are dimmed.
struct BadgeCell: View {
    let badge: Badge
    let earnedAt: Date?

    private var status: String {
        earnedAt.map { "Earned \($0.formatted(date: .abbreviated, time: .omitted))" } ?? "Locked"
    }

    var body: some View {
        VStack(spacing: 8) {
            ZStack(alignment: .bottomTrailing) {
                Image(badge.imageName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 76, height: 76)
                    .saturation(earnedAt == nil ? 0 : 1)
                    .opacity(earnedAt == nil ? 0.4 : 1)
                if earnedAt == nil {
                    Image(systemName: "lock.fill")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                        .padding(5)
                        .background(.regularMaterial, in: Circle())
                        .accessibilityHidden(true)
                }
            }
            Text(badge.name)
                .font(.headline)
                .multilineTextAlignment(.center)
            Text(badge.detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Text(status)
                .font(.caption.weight(.semibold))
                .foregroundStyle(earnedAt == nil ? Color.secondary : Color.accentColor)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(badge.name). \(badge.detail) \(status).")
    }
}

/// Every badge, grouped by category. Earned badges are in colour and locked ones are dimmed.
struct BadgeGrid: View {
    let earned: [EarnedBadge]

    var body: some View {
        let dates = Dictionary(earned.map { ($0.id, $0.earnedAt) }, uniquingKeysWith: min)
        VStack(alignment: .leading, spacing: 18) {
            ForEach(Badge.Category.allCases, id: \.self) { category in
                VStack(alignment: .leading, spacing: 10) {
                    Text(category.rawValue).font(.headline).accessibilityAddTraits(.isHeader)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                        ForEach(Badge.all.filter { $0.category == category }) { badge in
                            BadgeCell(badge: badge, earnedAt: dates[badge.id])
                                .padding(12)
                                .frame(maxWidth: .infinity)
                                .background(Color(uiColor: .secondarySystemGroupedBackground),
                                            in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                    }
                }
            }
        }
    }
}

/// The badges of one profile, opened from the profile list. Reading them does not sign in to the profile.
/// When app lock is on, the device owner must unlock first, the same as for progress.
struct ProfileBadgesSheet: View {
    let summary: LearnerSummary
    let folder: URL
    let busy: Bool
    let onSignIn: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var earned: [EarnedBadge]?
    @State private var message = ""

    private var name: String { summary.learner.name }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(spacing: 14) {
                        ProfileAvatar(symbol: summary.profile?.avatar ?? LearnerProfile.defaultAvatar,
                                      tint: Color(red: 1, green: 0.68, blue: 0.32), size: 56)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(name).font(.title2.bold())
                            Text(earned.map { "\($0.count) of \(Badge.all.count) badges earned" } ?? "Badges")
                                .foregroundStyle(.secondary)
                        }
                    }
                    if !message.isEmpty {
                        Text(message).font(.footnote).foregroundStyle(.red)
                    }
                    if let earned {
                        BadgeGrid(earned: earned)
                    } else if message.isEmpty {
                        ProgressView("Loading badges")
                            .frame(maxWidth: .infinity)
                    }
                    Button {
                        dismiss()
                        onSignIn()
                    } label: {
                        Label("Sign in to \(name)", systemImage: "person.crop.circle.fill.badge.checkmark")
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
            .navigationTitle("Badges")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .task { await load() }
        }
    }

    private func load() async {
        if UserDefaults.standard.bool(forKey: "HeatLab.requireDeviceOwner") {
            let unlocked = (try? await StudyAPI.authenticateDeviceOwner("View \(name)’s badges")) ?? false
            guard unlocked else {
                message = "Unlock to see this profile’s badges."
                return
            }
        }
        let folder = folder
        earned = await Task.detached { BadgeBook.earned(in: folder) }.value
    }
}
