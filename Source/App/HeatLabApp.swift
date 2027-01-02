import SwiftUI
import LocalAuthentication
import UserNotifications
import Security

final class ReminderRouter: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate, ObservableObject {
    @Published var openPractice = false

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                           didReceive response: UNNotificationResponse) async {
        guard response.notification.request.identifier == Reminders.identifier,
              response.actionIdentifier == UNNotificationDefaultActionIdentifier else { return }
        await MainActor.run { self.openPractice = true }
    }
}

@main
struct HeatLabApp: App {
    @UIApplicationDelegateAdaptor(ReminderRouter.self) private var router
    var body: some Scene {
        WindowGroup { AppRoot().environmentObject(router).fontDesign(.rounded) }
    }
}

/// Which profile sheet is open: a new profile, or the signed-in profile's details.
private enum ProfileEdit: Identifiable {
    case new, edit
    var id: Self { self }
}

/// Each profile has its own study data, and each event has its own store. The study view is rebuilt when the topic or profile changes.
@MainActor
private struct AppRoot: View {
    @EnvironmentObject private var router: ReminderRouter
    @AppStorage("HeatLab.lastLearnerID") private var lastLearnerID = ""
    private let registry = LearnerRegistry.appDefault()
    @State private var learners: [Learner] = []
    @State private var summaries: [LearnerSummary] = []
    @State private var learner: Learner?
    @State private var profile: LearnerProfile?
    @State private var topic: Topic?
    @State private var showingTopics = false
    @State private var showingProfiles = false
    @State private var editing: ProfileEdit?
    @State private var deleting: Learner?
    @State private var message = ""
    @State private var busy = false

    var body: some View {
        Group {
            if let topic, let learner {
                StudyHome(topic: topic, learner: learner, profile: profile,
                          saveProfile: { save($0, mode: .edit) }, switchProfile: switchProfile,
                          profiles: summaries, quickSwitch: quickSwitch) {
                    self.topic = nil
                }
                .id(topic.id + "/" + learner.id)
            } else {
                NavigationStack {
                    TitlePage(profile: profile, hasProfiles: !learners.isEmpty, message: message, explore: explore,
                              switchProfile: { showingProfiles = true },
                              editProfile: { editing = .edit },
                              createProfile: { editing = .new })
                        .navigationDestination(isPresented: $showingTopics) {
                            if let learner {
                                Topics(learnerID: learner.id, favorites: profile?.favorites ?? []) { self.topic = $0 }
                            }
                        }
                        .navigationDestination(isPresented: $showingProfiles) {
                            ProfilePicker(summaries: summaries, currentID: learner?.id, busy: busy, message: message,
                                          onSignIn: signIn,
                                          onCreate: { editing = .new },
                                          onDelete: { deleting = $0 })
                        }
                }
                .onChange(of: router.openPractice, initial: true) { _, requested in
                    if requested { explore() }
                }
            }
        }
        .onAppear(perform: reloadLearners)
        .sheet(item: $editing) { mode in
            ProfileEditor(profile: mode == .edit ? profile : nil) { save($0, mode: mode) }
        }
        .confirmationDialog("Delete this profile?", isPresented: Binding(
            get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible) {
            Button("Delete profile and progress", role: .destructive) {
                if let deleting { delete(deleting) }
            }
            Button("Keep profile", role: .cancel) { deleting = nil }
        } message: {
            Text("\(deleting?.name ?? "This profile")’s progress on this device will be removed.")
        }
    }

    /// Profiles most recently used first, with the details shown in the picker and profile menu.
    private func reloadLearners() {
        learners = registry.ordered((try? registry.all()) ?? [])
        summaries = learners.map { LearnerSummary(learner: $0, profile: registry.profile(for: $0.id)) }
    }

    /// Explore topics: go straight in when a profile is signed in, resume the last profile used here, or choose one.
    private func explore() {
        if learner != nil {
            showingTopics = true
        } else if let last = learners.first(where: { $0.id == lastLearnerID }) {
            signIn(last)
        } else {
            showingProfiles = true
        }
    }

    private func signIn(_ selected: Learner) {
        enter(selected)
        showingProfiles = false
        showingTopics = true
    }

    /// Switches profiles from a study screen. The open event stays open, and the study view reloads for the new profile.
    private func quickSwitch(_ selected: Learner) {
        guard selected.id != learner?.id else { return }
        enter(selected)
    }

    private func enter(_ selected: Learner) {
        // Topics browses the division saved in the profile.
        if let loaded = registry.profile(for: selected.id) {
            UserDefaults.standard.set(loaded.division, forKey: LearnerRegistry.divisionKey(selected.id))
        }
        learner = selected
        profile = registry.profile(for: selected.id)
        lastLearnerID = selected.id
        registry.recordSignIn(selected.id)
        message = ""
        reloadLearners()
    }

    private func switchProfile() {
        topic = nil
        learner = nil
        profile = nil
        showingTopics = false
        reloadLearners()
        showingProfiles = true
    }

    private func save(_ saved: LearnerProfile, mode: ProfileEdit) {
        do {
            let target: Learner
            if mode == .edit, let learner {
                try registry.saveProfile(saved, for: learner.id)
                target = learner
            } else {
                target = try registry.create(saved)
            }
            apply(saved, to: target)
            reloadLearners()
            message = ""
            if mode == .new {
                signIn(target)
            } else {
                self.learner = learners.first { $0.id == target.id }
                profile = saved
            }
        } catch {
            message = "Couldn’t save the profile. Try again."
        }
    }

    /// Division and My topics belong to one profile, so they are stored under its ID. Favorites join My topics.
    private func apply(_ saved: LearnerProfile, to target: Learner) {
        let defaults = UserDefaults.standard
        defaults.set(saved.division, forKey: LearnerRegistry.divisionKey(target.id))
        let key = LearnerRegistry.myTopicsKey(target.id)
        let existing = Set((defaults.string(forKey: key) ?? "").split(separator: ",").map(String.init))
        let merged = existing.union(saved.favorites.map { Topic.event($0).id })
        defaults.set(merged.sorted().joined(separator: ","), forKey: key)
    }

    /// Deleting a profile removes its progress, so the device owner must confirm it.
    private func delete(_ target: Learner) {
        deleting = nil
        guard !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                let reason = "Confirm deletion of the \(target.name) profile and its progress."
                guard try await StudyAPI.authenticateDeviceOwner(reason) else { return }
                try registry.remove(target.id)
                if lastLearnerID == target.id { lastLearnerID = "" }
                if learner?.id == target.id { switchProfile() }
                reloadLearners()
                message = ""
            } catch let error as LAError where error.code == .userCancel || error.code == .systemCancel || error.code == .appCancel {
                message = ""
            } catch StudyError.cancelled {
                message = ""
            } catch {
                message = "Couldn’t delete the profile. Try again."
            }
        }
    }
}

private struct TitlePage: View {
    let profile: LearnerProfile?
    let hasProfiles: Bool
    let message: String
    let explore: () -> Void
    let switchProfile: () -> Void
    let editProfile: () -> Void
    let createProfile: () -> Void
    private let amber = Color(red: 1, green: 0.68, blue: 0.32)
    private let navy = Color(red: 0.035, green: 0.07, blue: 0.16)

    var body: some View {
        GeometryReader { page in
            ScrollView {
                VStack(spacing: 0) {
                    Spacer(minLength: 24)
                    atom(side: min(page.size.width * 0.8, page.size.height * 0.42, 360))
                    wordmark
                    Spacer(minLength: 32)
                    profileCard
                        .frame(maxWidth: 400)
                        .padding(.bottom, 20)
                    Spacer(minLength: 12)
                    Button(action: explore) {
                        HStack(spacing: 12) {
                            Text("Explore topics")
                            Image(systemName: "arrow.right").accessibilityHidden(true)
                        }
                        .font(.headline)
                        .foregroundStyle(navy)
                        .padding(.vertical, 18)
                        .frame(maxWidth: .infinity)
                        .background(amber.gradient, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .frame(maxWidth: 400)
                    if !message.isEmpty {
                        Text(message).font(.footnote).foregroundStyle(amber).padding(.top, 10)
                    }
                    Text("Profiles stay on this device. Each keeps its own lessons, cards, scores and notes.")
                        .font(.footnote).foregroundStyle(Color(red: 0.76, green: 0.84, blue: 0.96))
                        .multilineTextAlignment(.center).frame(maxWidth: 400).padding(.top, 14)
                        .padding(.bottom, 28)
                }
                .padding(.horizontal, 28)
                .frame(maxWidth: .infinity, minHeight: page.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .foregroundStyle(.white)
        .background {
            LinearGradient(colors: [Color(red: 0.09, green: 0.17, blue: 0.33), navy],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        }
        .navigationTitle("HeatLab")
        .toolbar(.hidden, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }

    /// The signed-in profile's greeting, or the way to choose or create one. Each profile keeps its own progress.
    @ViewBuilder private var profileCard: some View {
        if let profile {
            VStack(spacing: 6) {
                ProfileAvatar(symbol: profile.avatar, tint: amber, size: 56)
                    .padding(.bottom, 4)
                Text("Hi, \(profile.name)")
                    .font(.title3.weight(.semibold))
                    .multilineTextAlignment(.center)
                Text("Grade \(profile.grade)")
                    .font(.subheadline)
                    .foregroundStyle(Color(red: 0.76, green: 0.84, blue: 0.96))
                HStack(spacing: 24) {
                    Button("Edit profile", action: editProfile)
                    Button("Switch profile", action: switchProfile)
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(amber)
                .padding(.top, 4)
            }
            .frame(maxWidth: .infinity)
        } else if hasProfiles {
            Button(action: switchProfile) {
                Label("Choose profile", systemImage: "person.2.fill")
                    .font(.headline)
                    .foregroundStyle(amber)
                    .padding(.vertical, 14)
                    .frame(maxWidth: .infinity)
                    .overlay(Capsule().stroke(amber, lineWidth: 1.5))
            }
            .buttonStyle(.plain)
        } else {
            Button(action: createProfile) {
                Label("Create profile", systemImage: "person.crop.circle.badge.plus")
                    .font(.headline)
                    .foregroundStyle(amber)
                    .padding(.vertical, 14)
                    .frame(maxWidth: .infinity)
                    .overlay(Capsule().stroke(amber, lineWidth: 1.5))
            }
            .buttonStyle(.plain)
        }
    }

    private var wordmark: some View {
        let heat = Text("HEAT")
            .font(.system(size: 78, weight: .black).width(.condensed))
            .fontDesign(.default)
            .tracking(-2)
        let lab = Text("Lab")
            .font(.system(size: 82, weight: .bold, design: .serif).italic())
            .foregroundStyle(amber)

        return VStack(spacing: 10) {
            Text("\(heat)\(lab)")
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .accessibilityLabel("HeatLab")
                .accessibilityAddTraits(.isHeader)
            Text("Science Olympiad practice")
                .textCase(.uppercase)
                .font(.system(.subheadline, design: .monospaced, weight: .semibold))
                .tracking(1.5)
                .minimumScaleFactor(0.85)
                .multilineTextAlignment(.center)
                .foregroundStyle(Color(red: 0.76, green: 0.84, blue: 0.96))
        }
    }

    private func atom(side: CGFloat) -> some View {
        ZStack {
            ForEach(0..<3) { orbit in
                ZStack {
                    Ellipse().stroke(.white.opacity(0.55), lineWidth: 1.5)
                    Circle()
                        .fill(orbit == 1 ? amber : Color.cyan)
                        .frame(width: side * 0.055)
                        .offset(x: side * 0.46)
                }
                .frame(width: side * 0.92, height: side * 0.35)
                .rotationEffect(.degrees(Double(orbit) * 120 - 15))
            }
            Circle()
                .fill(LinearGradient(colors: [.yellow, amber, .orange, .red],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: side * 0.34)
                .shadow(color: .orange.opacity(0.55), radius: side * 0.1)
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }
}

private enum Page: String, CaseIterable {
    case today = "Today", learn = "Learn", cards = "Cards", practice = "Practice", stats = "Progress", mistakes = "Mistakes"
    var icon: String {
        switch self {
        case .today: "sun.max.fill"
        case .learn: "book.fill"
        case .cards: "rectangle.stack.fill"
        case .practice: "pencil.line"
        case .stats: "chart.bar.fill"
        case .mistakes: "exclamationmark.triangle.fill"
        }
    }
}

/// The Practice tab's test pages. Each opens as its own page in the topic's study program.
private enum TestPage: Hashable { case daily, random(RandomTestSource), weekly }

@MainActor
private struct StudyHome: View {
    @Environment(\.scenePhase) private var phase
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var size
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let topic: Topic
    let learner: Learner
    let profile: LearnerProfile?
    let saveProfile: (LearnerProfile) -> Void
    let switchProfile: () -> Void
    let profiles: [LearnerSummary]
    let quickSwitch: (Learner) -> Void
    let showTopics: () -> Void
    @ObservedObject private var colors = TopicColors.shared
    @State private var page = Page.today
    @State private var api: StudyAPI
    @State private var ready = false
    @State private var protected = false
    @State private var confirmReset = false
    @State private var showNotes = false
    @State private var message = ""
    @State private var data = Study()
    @State private var busy = false
    @State private var failed = false
    @State private var revealed = false
    @EnvironmentObject private var router: ReminderRouter
    @State private var slot = 0
    @State private var retry = false
    @AppStorage("HeatLab.cloudEndpoint") private var cloudEndpoint = ""
    @State private var cloudToken = CloudAccess.read()
    @State private var cloudEndpointDraft = UserDefaults.standard.string(forKey: "HeatLab.cloudEndpoint") ?? ""
    @State private var cloudTokenDraft = CloudAccess.read()
    @State private var cloudWorking = false
    @State private var cloudChecking = false
    @State private var cloudMessage = ""
    @State private var attemptedCloudDay = ""
    @State private var lastCloudAttempt = Date.distantPast
    @State private var offlineDay = ""
    @State private var cloudTask: Task<Void, Never>?
    @State private var cloudTicket = UUID()
    @State private var practicePath: [TestPage] = []
    @State private var weeklySlot = 0
    @AppStorage private var division: String
    @State private var editingProfile = false

    init(topic: Topic, learner: Learner, profile: LearnerProfile?, saveProfile: @escaping (LearnerProfile) -> Void,
         switchProfile: @escaping () -> Void, profiles: [LearnerSummary], quickSwitch: @escaping (Learner) -> Void,
         showTopics: @escaping () -> Void) {
        self.topic = topic
        self.learner = learner
        self.profile = profile
        self.saveProfile = saveProfile
        self.switchProfile = switchProfile
        self.profiles = profiles
        self.quickSwitch = quickSwitch
        self.showTopics = showTopics
        _api = State(initialValue: StudyAPI(topic: topic, learner: learner))
        _division = AppStorage(wrappedValue: "B", LearnerRegistry.divisionKey(learner.id))
    }

    /// Edit this profile, switch to another without leaving the event, or manage all profiles.
    private var profileMenu: some View {
        Menu {
            Button { editingProfile = true } label: { Label("Edit profile", systemImage: "pencil") }
            let others = profiles.filter { $0.learner.id != learner.id }
            if !others.isEmpty {
                Section("Switch to") {
                    ForEach(others) { other in
                        Button {
                            cancelCloudGeneration()
                            quickSwitch(other.learner)
                        } label: {
                            Label(other.learner.name, systemImage: other.profile?.avatar ?? LearnerProfile.defaultAvatar)
                        }
                    }
                }
            }
            Button {
                cancelCloudGeneration()
                switchProfile()
            } label: {
                Label("Manage profiles", systemImage: "person.2")
            }
        } label: {
            Label("Profile: \(profile?.name ?? learner.name)", systemImage: profile?.avatar ?? LearnerProfile.defaultAvatar)
                .labelStyle(.iconOnly)
        }
    }

    private var swatch: Swatch { colors.swatch(for: topic) }
    private var accent: Color { swatch.tint(scheme) }
    private var queue: [String] { data.cards }

    private func columns(_ minimum: CGFloat) -> [GridItem] {
        if size.isAccessibilitySize { return [GridItem(.flexible())] }
        return [GridItem(.adaptive(minimum: minimum), spacing: 12)]
    }

    var body: some View {
        Group {
            if !ready {
                if !busy && (failed || protected) {
                    ContentUnavailableView {
                        Label(protected ? "HeatLab is locked" : "Study data unavailable", systemImage: "lock.fill")
                    } description: {
                        Text(failed ? message : "Unlock to continue studying.")
                    } actions: {
                        Button(protected ? "Unlock" : "Try again") { send(.load) }
                    }
                } else { ProgressView("Opening HeatLab…") }
            } else {
                Group {
                    studyTabs
                }
                .disabled(busy)
                .alert("HeatLab", isPresented: $failed) {
                    Button("Reload") { send(.load) }
                } message: { Text(message) }
            }
        }
        .tint(accent)
        .onAppear {
            protected = api.requiresUnlock
            if !protected && !ready { send(.load) }
        }
        .onDisappear { api.lock() }
        .onChange(of: router.openPractice, initial: true) { _, requested in
            if requested && ready && !busy { showPractice() }
        }
        .onChange(of: phase) { _, value in
            if value == .background && api.requiresUnlock {
                cancelCloudGeneration()
                showNotes = false
                practicePath = []
                api.lock()
                ready = false
                protected = true
                confirmReset = false
                data = Study()
                revealed = false
            } else if value == .active && ready {
                send(.load)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            if ready { send(.load) }
        }
    }

    private var studyTabs: some View {
        TabView(selection: $page) {
            ForEach(Page.allCases, id: \.self) { tab in
                NavigationStack(path: testPath(for: tab)) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            switch tab {
                            case .today: dashboard
                            case .learn: if cloudWorking { cloudPreparation } else { learning }
                            case .cards: flashcards
                            case .practice: testsHub
                            case .stats: progress
                            case .mistakes: mistakeNotebook
                            }
                        }
                        .frame(maxWidth: 680).padding()
                        .frame(maxWidth: .infinity)
                    }
                    .background { TopicWash() }
                    .navigationDestination(for: TestPage.self) { testPage($0) }
                    .navigationTitle(tab.rawValue)
                    .toolbar {
                        if tab == .today || tab == .learn {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("Notes", systemImage: "square.and.pencil") { showNotes = true }
                                    .labelStyle(.titleAndIcon)
                            }
                        }
                        ToolbarItem(placement: .topBarLeading) {
                            profileMenu
                        }
                        ToolbarItem(placement: .topBarLeading) {
                            Button("Topics", systemImage: "square.grid.2x2", action: showTopics)
                                .labelStyle(.titleAndIcon)
                        }
                        ToolbarItem(placement: .topBarTrailing) {
                            SwatchMenu(selected: swatch) { colors.set($0, for: topic) } content: {
                                Label("Color", systemImage: "paintpalette")
                            }
                            .labelStyle(.titleAndIcon)
                        }
                    }
                }
                .tabItem { Label(tab.rawValue, systemImage: tab.icon) }
                .tag(tab)
            }
        }
        .fullScreenCover(isPresented: $showNotes) {
            EventNotes(api: api, event: topic.title)
        }
        .sheet(isPresented: $editingProfile) {
            ProfileEditor(profile: profile) { saveProfile($0) }
        }
        .environment(\.topicSwatch, swatch)
    }

    private func showPractice() {
        retry = false
        slot = data.problems.firstIndex { data.responses[$0] == nil } ?? 0
        openTest(.daily)
        router.openPractice = false
    }

    /// Only the Practice tab pushes test pages; the other tabs keep an empty path.
    private func testPath(for tab: Page) -> Binding<[TestPage]> {
        tab == .practice ? $practicePath : .constant([])
    }

    /// Opens a test page on the Practice tab. Passing nil returns to the Practice tests list.
    private func openTest(_ test: TestPage?) {
        practicePath = test.map { [$0] } ?? []
        page = .practice
    }

    private func changeLock() {
        guard !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                try await api.setAppLock(!protected)
                protected = api.requiresUnlock
            } catch {
                message = "App lock is unchanged. Check your device passcode settings and try again."
                failed = true
            }
        }
    }

    @MainActor private func send(_ action: Action) {
        guard !busy else { return }
        busy = true
        failed = false
        Task {
            defer { busy = false }
            do {
                let updated: Study
                if ready { updated = try await api.perform(action, day: data.day) }
                else { updated = try await api.start() }
                if updated.day != data.day {
                    cancelCloudGeneration()
                    cloudMessage = ""
                    retry = false
                    slot = updated.problems.firstIndex { updated.responses[$0] == nil } ?? 0
                } else {
                    switch action {
                    case .reset:
                        retry = false
                        revealed = false
                        slot = 0
                        practicePath = []
                        weeklySlot = 0
                        cancelCloudGeneration()
                        attemptedCloudDay = ""
                        offlineDay = ""
                        page = .today
                    case .finish: page = .cards
                    case .rate: break
                    case .answer: retry = false
                    case .load, .answerExtra, .installDaily, .startWeekly, .answerWeekly, .submitWeekly: break
                    }
                }
                if data.cards.first != updated.cards.first { revealed = false }
                if case .rate = action { revealed = false }
                data = updated
                ready = true
                if router.openPractice { showPractice() }
                if case .load = action { prepareCloudIfNeeded() }
                if case .reset = action { prepareCloudIfNeeded() }
            } catch StudyError.locked {
                ready = false
            } catch StudyError.staleDay {
                message = "A new day has started. Reload to see today’s questions."
                failed = true
            } catch {
                message = "Couldn’t complete the request. Check your device unlock settings or reload your progress."
                failed = true
            }
        }
    }

    private var cloudConfigured: Bool { !cloudEndpoint.isEmpty && !cloudToken.isEmpty }

    private func cancelCloudGeneration() {
        cloudTask?.cancel()
        cloudTask = nil
        cloudTicket = UUID()
        cloudWorking = false
    }

    private func prepareCloudIfNeeded(force: Bool = false) {
        guard !cloudWorking, ready, cloudConfigured, let request = data.generationRequest,
              force || (offlineDay != request.day && (attemptedCloudDay != request.day || Date().timeIntervalSince(lastCloudAttempt) >= 300)) else { return }
        let endpoint = cloudEndpoint
        let token = cloudToken
        let ticket = UUID()
        cloudTicket = ticket
        cloudWorking = true
        attemptedCloudDay = request.day
        lastCloudAttempt = Date()
        offlineDay = ""
        cloudMessage = "Preparing your personalized lesson…"
        cloudTask = Task {
            defer {
                if cloudTicket == ticket {
                    cloudWorking = false
                    cloudTask = nil
                }
            }
            do {
                let generated = try await CloudStudyClient(endpoint: endpoint).generate(request, token: token)
                try Task.checkCancellation()
                guard cloudTicket == ticket, ready, data.day == request.day, data.generationRequest != nil else { return }
                if busy {
                    cloudMessage = "A study action is in progress. Your offline lesson is ready."
                    return
                }
                busy = true
                defer { busy = false }
                data = try await api.perform(.installDaily(request, generated), day: request.day)
                cloudMessage = "Your personalized lesson is ready."
            } catch {
                guard cloudTicket == ticket, !Task.isCancelled else { return }
                cloudMessage = "\(error.localizedDescription) Your offline lesson is ready."
            }
        }
    }

    private var cloudPreparation: some View {
        VStack(alignment: .leading, spacing: 16) {
            ProgressView("Preparing your personalized study plan…")
            Text("HeatLab is creating today's lesson and practice questions.").foregroundStyle(.secondary)
            Button("Use today's offline plan") {
                offlineDay = data.day
                cancelCloudGeneration()
                cloudMessage = "Today's offline study plan is ready."
            }.buttonStyle(.bordered)
        }.panel()
    }

    private func saveCloudConnection() {
        do {
            let client = try CloudStudyClient(endpoint: cloudEndpointDraft)
            let token = cloudTokenDraft.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !token.isEmpty else {
                cloudMessage = "Enter the gateway access token."
                return
            }
            guard CloudAccess.save(token) else {
                cloudMessage = "Could not save the gateway token."
                return
            }
            cancelCloudGeneration()
            cloudEndpoint = client.endpoint.absoluteString
            cloudEndpointDraft = cloudEndpoint
            cloudToken = token
            cloudTokenDraft = token
            attemptedCloudDay = ""
            offlineDay = ""
            if data.generationRequest != nil {
                prepareCloudIfNeeded(force: true)
            } else {
                checkCloudConnection()
            }
        } catch {
            cloudMessage = error.localizedDescription
        }
    }

    private func checkCloudConnection() {
        guard !cloudChecking, cloudConfigured else { return }
        cloudChecking = true
        let endpoint = cloudEndpoint
        let token = cloudToken
        Task {
            defer { cloudChecking = false }
            do {
                try await CloudStudyClient(endpoint: endpoint).checkConnection(token: token)
                guard endpoint == cloudEndpoint, token == cloudToken else { return }
                cloudMessage = "Cloud AI connection verified. New lessons generate automatically."
            } catch {
                guard endpoint == cloudEndpoint, token == cloudToken else { return }
                cloudMessage = error.localizedDescription
            }
        }
    }

    private var dashboard: some View {
        Group {
            if let event = Event.named(topic) {
                EventHero(event: event, swatch: swatch)
                QuickCheckCard(event: event, division: division)
            }
            VStack(alignment: .leading, spacing: 16) {
                if let profile {
                    HStack(spacing: 12) {
                        ProfileAvatar(symbol: profile.avatar, tint: accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(profile.greeting(at: Date())), \(profile.name).")
                                .font(.title3.weight(.bold))
                                .foregroundStyle(.white)
                            Text("Grade \(profile.grade)")
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.8))
                            if let days = profile.daysUntilCompetition(from: Date()), days >= 0 {
                                Text(days == 0 ? "Competition is today." : "\(days) \(days == 1 ? "day" : "days") until your competition.")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .padding(.top, 4)
                            }
                            Text("Daily goal \(profile.goalMinutes) minutes · \(data.finishedSteps) of \(data.dailySteps) tasks done")
                                .font(.footnote)
                                .foregroundStyle(.white.opacity(0.8))
                            if !profile.favorites.isEmpty {
                                Text("Favorites: " + profile.favorites.joined(separator: " · "))
                                    .font(.footnote)
                                    .foregroundStyle(.white.opacity(0.8))
                            }
                        }
                    }
                }
                HStack {
                    Label(topic.title, systemImage: "flame.fill").font(.headline.weight(.heavy)).foregroundStyle(.white)
                    Spacer()
                    Text("2027").font(.caption2.weight(.semibold)).tracking(1.5).foregroundStyle(.white.opacity(0.8))
                }
                HStack(alignment: .center, spacing: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Today’s lab").font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.85))
                        Text(data.currentLesson?.title ?? "Daily study").font(.system(.largeTitle, design: .rounded, weight: .heavy))
                        Text(data.currentLesson?.level ?? "Foundation").font(.subheadline.weight(.medium))
                    }
                    Spacer(minLength: 0)
                    if !size.isAccessibilitySize { HeatDial(fraction: Double(data.finishedSteps) / Double(data.dailySteps)) }
                }
                Button(data.dailyFinished ? "Review lesson" : "Begin lesson") { page = .learn }
                    .primaryAction().tint(.white).foregroundStyle(swatch.deep)
            }
            .foregroundStyle(.white).padding(22).frame(maxWidth: .infinity, alignment: .leading)
            .background(LinearGradient(colors: [swatch.tint(scheme), swatch.deep], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 30))
            .shadow(color: swatch.deep.opacity(0.35), radius: 16, y: 8)
            HStack(alignment: .firstTextBaseline) {
                Text("Today’s progress").font(.title2.bold())
                Spacer()
                Text("\(data.finishedSteps)/\(data.dailySteps) tasks").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            }
            ProgressView(value: Double(data.finishedSteps), total: Double(data.dailySteps)).tint(accent)
                .accessibilityLabel("Today’s progress")
            Text(data.finishedSteps == data.dailySteps ? "Daily study complete!" : "Finish the lesson and answer all \(data.problems.count) daily questions.").font(.subheadline).foregroundStyle(.secondary)
            rotationNotice(.daily)
            if !data.extraProblems.isEmpty {
                Button {
                    retry = false
                    slot = data.problems.count + (data.extraProblems.firstIndex { data.extraResponses[$0] == nil } ?? 0)
                    openTest(.daily)
                } label: {
                    Label("Extra practice • \(data.extraResponses.count) of \(data.extraProblems.count) answered", systemImage: "plus.circle")
                }.buttonStyle(.bordered)
            }
            if cloudWorking { cloudPreparation }
            else if data.generatedLesson != nil { Label("Personalized cloud lesson ready", systemImage: "sparkles").foregroundStyle(accent).font(.subheadline) }
            else if !cloudMessage.isEmpty { Text(cloudMessage).font(.footnote).foregroundStyle(.secondary) }
            if !cloudConfigured && data.generatedLesson == nil {
                Button { page = .stats } label: { Label("Cloud AI connection required", systemImage: "icloud.slash") }.font(.subheadline)
            } else if !cloudWorking && cloudConfigured && data.generationRequest != nil {
                Button("Generate personalized lesson") { prepareCloudIfNeeded(force: true) }.font(.subheadline)
            }
            LazyVGrid(columns: columns(150), spacing: 12) {
                tile(.learn, data.dailyFinished ? "Lesson complete" : "5-minute lesson")
                tile(.cards, queue.isEmpty ? "All caught up" : "\(queue.count) to review")
                tile(.practice, "\(data.responses.count) of \(data.problems.count) answered")
                tile(.stats, "\(data.completedLessons) units completed")
            }
            if data.currentLesson?.completed == true {
                Label("Unit reward earned", systemImage: "star.circle.fill").foregroundStyle(accent).font(.subheadline)
            }
            randomTests
            Button { openTest(.weekly) } label: {
                HStack(spacing: 14) {
                    Image(systemName: "flag.checkered").font(.title).foregroundStyle(accent)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Weekly challenge").font(.headline)
                        Text(data.weekly?.submitted == true ? "View this week’s results" : "Test your competition skills").font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(.secondary)
                }.panel()
            }.buttonStyle(.plain)
            rotationNotice(.weekly)
        }
    }

    private func tile(_ destination: Page, _ subtitle: String) -> some View {
        Button { if destination == .practice { openTest(nil) } else { page = destination } } label: {
            HStack {
                Image(systemName: destination.icon).foregroundStyle(accent)
                    .frame(width: 42, height: 42).background(accent.opacity(0.12), in: Circle())
                VStack(alignment: .leading) {
                    Text(destination.rawValue).font(.headline)
                    Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
            }.panel()
        }.buttonStyle(.plain)
    }

    private func lessonContent(_ content: LessonContent) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(content.explanation)
            if let example = content.example {
                Text("Worked example").font(.headline).accessibilityAddTraits(.isHeader)
                Text(example)
            }
            if !content.summary.isEmpty {
                Divider()
                Label("Summary", systemImage: "list.bullet")
                    .font(.headline).foregroundStyle(accent).accessibilityAddTraits(.isHeader)
                Text(content.summary)
            }
        }.lineSpacing(5)
    }

    /// Rewards roadmap, phase 1: shown once the current unit is complete. Derived from saved completions.
    private var rewardPanel: some View {
        let next = data.lessons.first { !$0.completed }
        return VStack(alignment: .leading, spacing: 10) {
            Label("Unit complete", systemImage: "star.circle.fill")
                .font(.headline).foregroundStyle(accent).accessibilityAddTraits(.isHeader)
            Text("You finished \(data.currentLesson?.title ?? "this unit").")
            Text("\(data.completedLessons) of \(data.lessons.count) units finished").foregroundStyle(.secondary)
            if let next { Text("Next unit: \(next.title)") }
            else { Text("All units are finished. Keep your skills sharp with flashcards and practice.") }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel()
        .accessibilityElement(children: .combine)
    }

    /// Rewards roadmap, phase 4: a one-time banner for rewards earned by the last completion.
    /// It stays until the next action, which refreshes the snapshot, and is announced once.
    private var rewardBanner: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Reward earned", systemImage: "star.circle.fill")
                .font(.headline).foregroundStyle(accent).accessibilityAddTraits(.isHeader)
            ForEach(data.newRewards, id: \.self) { id in Text(rewardName(id)) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel()
        .accessibilityElement(children: .combine)
    }

    private func rewardName(_ id: String) -> String {
        if id.hasPrefix("unit:") {
            let unit = String(id.dropFirst(5))
            return "Unit complete: \(data.lessons.first { $0.id == unit }?.title ?? unit)"
        }
        if id == Reward.streakID { return "Three days in a row" }
        if let units = Reward.milestoneUnits.first(where: { id == Reward.milestoneID($0) }) {
            return "\(units) \(units == 1 ? "unit" : "units") finished"
        }
        return "Reward"
    }

    private var learning: some View {
        Group {
            if !data.newRewards.isEmpty { rewardBanner.transition(.opacity) }
            if data.currentLesson?.completed == true { rewardPanel }
            if let lesson = data.currentLesson {
                Text(lesson.title).font(.title.bold())
                if lesson.id == "pilot" { ThermalDiagram() }
                if data.generatedLesson != nil { Label("AI-personalized lesson", systemImage: "sparkles").font(.subheadline).foregroundStyle(accent) }
                lessonContent(LessonContent(lesson.text, personalized: data.generatedLesson)).panel()
                if data.dailyFinished {
                    Button("Review flashcards") { page = .cards }.primaryAction()
                } else {
                    Button("Finish lesson and review") { send(.finish) }.primaryAction()
                }
            }
            Text("Curriculum map").font(.title2.bold())
            Text("\(data.completedLessons) of \(data.lessons.count) units finished").foregroundStyle(.secondary)
            ForEach(Array(data.lessons.enumerated()), id: \.element.id) { index, lesson in
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: lesson.completed ? "checkmark.circle.fill" : lesson.id == data.lessonID ? "circle.inset.filled" : "circle")
                        .font(.title2).foregroundStyle(lesson.completed || lesson.id == data.lessonID ? accent : .secondary)
                    VStack(alignment: .leading, spacing: 7) {
                        Text("Unit \(index + 1) • \(lesson.completed ? "Completed" : lesson.id == data.lessonID ? "In progress" : "Upcoming")")
                            .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        DisclosureGroup {
                            lessonContent(LessonContent(lesson.text)).padding(.top, 8)
                        } label: { Text(lesson.title).font(.headline) }
                        if lesson.total > 0 { Text("\(lesson.level) · \(lesson.correct)/\(lesson.total) correct").font(.caption).foregroundStyle(.secondary) }
                    }
                }.panel()
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: data.newRewards)
        .onChange(of: data.newRewards) { _, earned in
            guard !earned.isEmpty else { return }
            AccessibilityNotification.Announcement("Reward earned. " + earned.map(rewardName).joined(separator: ". ")).post()
        }
    }


    /// Rewards roadmap, phases 2 and 3: unit rewards with dates, and milestone and streak badges.
    private var rewardsPanel: some View {
        let units = data.rewards.filter { $0.kind == .unit }
        return VStack(alignment: .leading, spacing: 12) {
            Text("Rewards").font(.headline).accessibilityAddTraits(.isHeader)
            Text("\(units.count) unit \(units.count == 1 ? "reward" : "rewards") earned").font(.title2.bold())
            ForEach(units) { reward in
                let unit = data.lessons.first { $0.id == reward.unitID }?.title ?? reward.unitID ?? "Unit"
                Text("\(unit) • \(reward.earnedAt.formatted(date: .abbreviated, time: .omitted))")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(Reward.milestoneUnits, id: \.self) { count in
                badge("\(count) \(count == 1 ? "unit" : "units") finished",
                      earned: data.rewards.contains { $0.id == Reward.milestoneID(count) })
            }
            badge("Three days in a row", earned: data.rewards.contains { $0.id == Reward.streakID })
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel()
    }

    private func badge(_ title: String, earned: Bool) -> some View {
        Label(title, systemImage: earned ? "star.circle.fill" : "lock.circle")
            .foregroundStyle(earned ? accent : .secondary)
            .accessibilityLabel("\(title), \(earned ? "earned" : "locked")")
    }

    @ViewBuilder private var flashcards: some View {
        if let i = queue.first, let card = data.cardCatalog.first(where: { $0.id == i }) {
            Text("\(queue.count) remaining").font(.headline).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 24) {
                Label("Recall", systemImage: "brain.head.profile").foregroundStyle(accent)
                Text(card.front).font(.title2.bold())
                if revealed {
                    Divider()
                    Text(card.back).font(.title3)
                } else {
                    Button("Show answer") { revealed = true }.primaryAction()
                }
            }.panel()
            if revealed {
                Text("How did that feel?").font(.headline)
                LazyVGrid(columns: columns(88)) {
                    ForEach(0..<3) { rating in
                        Button { send(.rate(i, rating)) } label: {
                            Text(["Again","Hard","Got it"][rating]).frame(maxWidth: .infinity, minHeight: 44)
                        }.buttonStyle(.bordered)
                    }
                }
            }
        } else {
            Label("Review complete", systemImage: "checkmark.seal.fill").font(.title2.bold())
            Button("Go to daily practice") { openTest(.daily) }.primaryAction()
        }
        Text("Browse all cards").font(.headline)
        ForEach(data.cardCatalog) { card in
            DisclosureGroup(card.front) {
                Text(card.back).padding(.top, 8)
            }.panel()
        }
    }

    /// The Practice tab's list of tests. Each test opens on its own page.
    private var testsHub: some View {
        VStack(alignment: .leading, spacing: 14) {
            testRow(.daily, "pencil.line", "Daily test", "\(data.responses.count) of \(data.problems.count) answered today")
            randomTests
            testRow(.weekly, "flag.checkered", "Weekly test",
                    data.weekly?.submitted == true ? "View this week’s results" : "Test your competition skills")
        }
    }

    private var randomTests: some View {
        let pastCount = data.randomQuestions(from: .competition).count
        return VStack(alignment: .leading, spacing: 10) {
            Label("Random test", systemImage: "shuffle").font(.headline)
            testRow(.random(.competition), "trophy", "Real SciOly questions",
                    pastCount == 0 ? "No past tests available for this event yet" :
                        "\(pastCount) past competition questions, including adaptations")
                .disabled(pastCount == 0)
            testRow(.random(.ai), "sparkles", "AI-generated questions",
                    "Shuffle saved AI questions or generate more")
        }
    }

    private func testRow(_ test: TestPage, _ icon: String, _ title: String, _ subtitle: String) -> some View {
        Button { openTest(test) } label: {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.title).foregroundStyle(accent)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.headline)
                    Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }.panel()
        }.buttonStyle(.plain)
    }

    /// Each test page is pushed onto the Practice tab.
    @ViewBuilder private func testPage(_ test: TestPage) -> some View {
        switch test {
        case .random(let source):
            RandomTestPage(study: data, source: source, endpoint: cloudEndpoint, token: cloudToken)
        case .daily, .weekly:
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    rotationNotice(test)
                    if test == .weekly { weeklyPractice }
                    else if cloudWorking { cloudPreparation }
                    else { practice }
                }
                .frame(maxWidth: 680).padding()
                .frame(maxWidth: .infinity)
            }
            .background { TopicWash() }
            .navigationTitle(test == .weekly ? "Weekly test" : "Daily test")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { if test == .weekly { weeklySlot = 0 } }
        }
    }

    @ViewBuilder private var practice: some View {
        let allProblems = data.problems + data.extraProblems
        if allProblems.indices.contains(slot), let item = data.problemCatalog[allProblems[slot]] {
            let i = item.id
            let extra = slot >= data.problems.count
            let history = extra ? (data.extraResponses[i].map { [$0] } ?? []) : (data.responses[i] ?? [])
            let answered = !history.isEmpty && !retry
            Text("Daily lab • \(data.responses.count)/\(data.problems.count)").font(.headline)
            ProgressView(value: Double(data.responses.count), total: Double(data.problems.count))
            Picker("Problem", selection: Binding(get: { slot }, set: { slot = $0; retry = false })) {
                ForEach(allProblems.indices, id: \.self) { n in
                    Text(n < data.problems.count ? String(n + 1) : "+\(n - data.problems.count + 1)")
                        .accessibilityLabel(n < data.problems.count ? "Daily question \(n+1)" : "Extra question \(n - data.problems.count + 1)")
                        .tag(n)
                }
            }.pickerStyle(.segmented)
            if extra {
                Text("Extra practice • Optional and unscored").font(.subheadline.bold()).foregroundStyle(accent)
            }
            Text(data.lessons.first { $0.id == item.conceptID }?.title ?? "Practice").font(.subheadline).foregroundStyle(.secondary)
            HStack {
                Label(item.source == "Cloud AI" ? "AI practice" : item.source == "HeatLab" ? "Practice" : "Competition sample", systemImage: item.source == "Cloud AI" ? "sparkles" : "atom")
                Spacer()
                Text(["Foundation", "Developing", "Competition"][max(0,min(2,item.difficulty-1))])
            }.font(.caption.weight(.semibold)).foregroundStyle(accent)
            Text(item.question).font(.title2.bold())
            ForEach(item.choices.indices, id: \.self) { j in
                Button { send(extra ? .answerExtra(i, j) : .answer(i, j, history.count + 1)) } label: {
                    HStack {
                        Text(item.choices[j]).font(.headline)
                        Spacer()
                        if answered && j == item.answer {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(accent).accessibilityLabel("Correct answer")
                        } else if answered && history.last == j {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.orange).accessibilityLabel("Your answer")
                        }
                    }.panel()
                }.buttonStyle(.plain).disabled(answered)
            }
            if answered {
                let hit = history.last == item.answer
                VStack(alignment: .leading, spacing: 10) {
                    Text(hit ? "Correct!" : "Let’s look closer").font(.headline)
                    Text(item.why)
                    if !extra && !hit { Button("Try again") { retry = true }.buttonStyle(.bordered) }
                }.panel()
                if let next = data.extraProblems.firstIndex(where: { data.extraResponses[$0] == nil }),
                   extra || data.responses.count == data.problems.count {
                    Button("Next extra question") { slot = data.problems.count + next }.primaryAction()
                } else if let next = data.problems.firstIndex(where: { data.responses[$0] == nil }) {
                    Button("Next problem") { slot = next }.primaryAction()
                } else {
                    Button("See progress") { page = .stats }.primaryAction()
                }
            }
        }
    }

    /// The countdown to the next change of questions. It reloads the study plan when the change arrives.
    @ViewBuilder private func rotationNotice(_ test: TestPage) -> some View {
        switch test {
        case .daily:
            if let next = data.nextDailyChange {
                RotationCountdown(label: "Today’s questions change in", until: next) { send(.load) }
            }
        case .weekly:
            if let next = data.nextWeeklyChange {
                let label = data.weekly == nil ? "New weekly test in" :
                    data.weekly?.submitted == true ? "Next weekly test in" : "This week’s test closes in"
                RotationCountdown(label: label, until: next) { send(.load) }
            }
        default:
            EmptyView()
        }
    }

    @ViewBuilder private var weeklyPractice: some View {
        Text("Weekly challenge").font(.largeTitle.bold())
        if let test = data.weekly {
            if test.submitted {
                VStack(alignment: .leading, spacing: 10) {
                    Label("Challenge complete", systemImage: "trophy.fill").foregroundStyle(accent)
                    Text("\(test.score) / \(test.problems.count)").font(.system(.largeTitle, design: .rounded, weight: .heavy))
                    Text("Review the correct answers and explanations below.")
                }.panel()
                ForEach(test.problems, id: \.self) { id in
                    if let problem = data.problemCatalog[id] {
                        AnswerReview(problem: problem, response: test.responses[id])
                    }
                }
            } else if test.problems.indices.contains(weeklySlot), let problem = data.problemCatalog[test.problems[weeklySlot]] {
                Text("Question \(weeklySlot + 1) of \(test.problems.count) • \(test.responses.count) answered").font(.subheadline).foregroundStyle(.secondary)
                ProgressView(value: Double(test.responses.count), total: Double(test.problems.count))
                Text(problem.question).font(.title2.bold())
                ForEach(problem.choices.indices, id: \.self) { choice in
                    Button { send(.answerWeekly(problem.id,choice)) } label: {
                        HStack {
                            Text(problem.choices[choice]).font(.headline)
                            Spacer()
                            Image(systemName: test.responses[problem.id] == choice ? "largecircle.fill.circle" : "circle")
                                .foregroundStyle(accent)
                        }.panel()
                    }.buttonStyle(.plain)
                }
                HStack {
                    Button("Previous") { weeklySlot -= 1 }.buttonStyle(.bordered).disabled(weeklySlot == 0)
                    Spacer()
                    Button("Next") { weeklySlot += 1 }.primaryAction().disabled(weeklySlot + 1 >= test.problems.count)
                }
                Button("Submit test") { send(.submitWeekly) }.primaryAction().disabled(test.responses.count != test.problems.count)
                Text("Answers and explanations unlock after submission. An unsubmitted test is not scored when the week ends.").font(.footnote).foregroundStyle(.secondary)
            }
        } else {
            Text("A fresh assessment each week draws from your completed units and competition sample questions. Your answers and score are saved.").panel()
            Button("Start this week’s test") { weeklySlot = 0; send(.startWeekly) }.primaryAction()
        }
    }

    private var progress: some View {
        Group {
            VStack(alignment: .leading, spacing: 12) {
                if let profile {
                    Text("Progress for \(profile.name)").font(.title3.bold())
                }
                Button("Switch profile") {
                    cancelCloudGeneration()
                    switchProfile()
                }
                .buttonStyle(.bordered)
                Label("Topic color", systemImage: "paintpalette").font(.headline)
                Text("Used for \(topic.title) across the app.").font(.footnote).foregroundStyle(.secondary)
                SwatchMenu(selected: swatch) { colors.set($0, for: topic) } content: {
                    HStack(spacing: 12) {
                        Circle().fill(accent).frame(width: 24, height: 24)
                        Text(swatch.name)
                        Spacer()
                        Image(systemName: "chevron.up.chevron.down").font(.caption.weight(.semibold))
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                }
            }.panel()
            VStack(alignment: .leading, spacing: 12) {
                Text("First attempts").font(.headline)
                if data.total == 0 { Text("No attempts yet") }
                else {
                    Text("\(data.correct) of \(data.total) correct").font(.title.bold())
                    ProgressView(value: Double(data.correct), total: Double(data.total))
                }
                Text("Retries don’t change your score.").foregroundStyle(.secondary)
            }.panel()
            VStack(alignment: .leading, spacing: 10) {
                Text("Curriculum completed").font(.headline)
                Text("\(data.completedLessons) of \(data.lessons.count) units").font(.title.bold())
                ProgressView(value: Double(data.completedLessons), total: Double(max(1,data.lessons.count)))
            }.panel()
            rewardsPanel
            Text("Progress by concept").font(.title2.bold())
            ForEach(data.lessons) { lesson in
                VStack(alignment: .leading, spacing: 8) {
                    Label(lesson.title, systemImage: lesson.completed ? "checkmark.seal.fill" : "circle").font(.headline)
                    Text("\(lesson.completed ? "Complete" : "Not completed") • \(lesson.level)").font(.caption).foregroundStyle(accent)
                    Text(lesson.total == 0 ? "No attempts yet" : "\(lesson.correct) of \(lesson.total) first attempts correct")
                        .foregroundStyle(.secondary)
                    if lesson.total > 0 {
                        ProgressView(value: Double(lesson.correct), total: Double(lesson.total))
                    }
                }.panel()
            }
            VStack(alignment: .leading, spacing: 12) {
                Text("Privacy and data").font(.headline)
                Button(protected ? "Turn off app lock" : "Enable app lock") { changeLock() }
                Text("Use device authentication when you return to HeatLab.").font(.footnote)
                Button("Reset study progress", role: .destructive) { confirmReset = true }
                    .confirmationDialog("Delete all notes, attempts, card schedules and lesson progress for this event?",
                                        isPresented: $confirmReset, titleVisibility: .visible) {
                        Button("Delete notes and progress", role: .destructive) { send(.reset) }
                        Button("Cancel", role: .cancel) {}
                    }
            }.panel()
            Text("Weekly results").font(.title2.bold())
            if data.weeklyHistory.isEmpty { Text("Your submitted weekly tests will appear here.").panel() }
            ForEach(data.weeklyHistory) { result in
                HStack {
                    Text("Week of \(result.week)")
                    Spacer()
                    Text("\(result.correct)/\(result.total)").font(.headline.monospacedDigit())
                }.panel()
            }
            VStack(alignment: .leading, spacing: 12) {
                Label("Cloud AI tutor", systemImage: "sparkles").font(.headline)
                Label(cloudConfigured ? "Automatic daily generation enabled" : "Waiting for gateway configuration", systemImage: cloudConfigured ? "checkmark.circle" : "icloud.slash")
                    .font(.subheadline).foregroundStyle(cloudConfigured ? accent : .secondary)
                Text("Once connected, personalized lessons and questions generate automatically. The gateway receives aggregate topic performance.").font(.footnote).foregroundStyle(.secondary)
                TextField("HTTPS gateway URL", text: $cloudEndpointDraft).textInputAutocapitalization(.never).autocorrectionDisabled().textFieldStyle(.roundedBorder).keyboardType(.URL)
                SecureField("Gateway access token", text: $cloudTokenDraft).textInputAutocapitalization(.never).autocorrectionDisabled().textFieldStyle(.roundedBorder)
                Button("Save cloud connection") { saveCloudConnection() }.buttonStyle(.borderedProminent).disabled(cloudWorking || cloudChecking)
                if cloudConfigured {
                    Button("Check connection") { checkCloudConnection() }.disabled(cloudWorking || cloudChecking)
                    Button("Retry today's generation") { prepareCloudIfNeeded(force: true) }.disabled(cloudWorking || cloudChecking || data.generationRequest == nil)
                    Button("Disconnect cloud AI", role: .destructive) {
                        cancelCloudGeneration()
                        cloudEndpoint = ""
                        cloudEndpointDraft = ""
                        cloudToken = ""
                        cloudTokenDraft = ""
                        _ = CloudAccess.save("")
                        cloudMessage = "Cloud AI disconnected."
                    }
                }
                if !cloudMessage.isEmpty { Text(cloudMessage).font(.footnote) }
                if cloudWorking || cloudChecking { ProgressView() }
            }.panel()
            ReminderSettings().panel()
        }
    }

    private var mistakeNotebook: some View {
        VStack(alignment: .leading, spacing: 12) {
            if data.mistakes.isEmpty { Text("Questions you miss will appear here.").panel() }
            ForEach(data.mistakes, id: \.self) { id in
                if let problem = data.problemCatalog[id] {
                    DisclosureGroup(problem.question) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(problem.choices[problem.answer]).bold()
                            Text(problem.why)
                        }.padding(.top, 8)
                    }.panel()
                }
            }
        }
    }
}

private struct RandomTestPage: View {
    @Environment(\.dismiss) private var dismiss
    let study: Study
    let source: RandomTestSource
    let endpoint, token: String
    @State private var generated: [Problem] = []
    @State private var generating = false
    @State private var generationError: String?
    @State private var selectedCount: Int?
    @State private var test: RandomTest?
    @State private var index = 0
    @State private var confirmEnd = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let test {
                    if let score = test.score {
                        results(test, score: score)
                    } else {
                        question(test)
                    }
                } else {
                    let pool = study.randomQuestions(from: source) + generated
                    if source == .ai {
                        aiOptions
                    }
                    if !pool.isEmpty {
                        setup(pool: pool)
                    } else if source == .ai && !generating {
                        Text("No saved AI questions for \(study.subject) yet.").foregroundStyle(.secondary)
                    }
                }
            }
            .frame(maxWidth: 680, alignment: .leading).padding()
            .frame(maxWidth: .infinity)
        }
        .id(index)
        .id(test?.score)
        .background { TopicWash() }
        .navigationTitle(source == .competition ? "Real SciOly questions" : "AI-generated questions")
        .navigationBarTitleDisplayMode(.inline)
        // An unfinished test leaves only through Close, so the discard prompt cannot be skipped.
        .navigationBarBackButtonHidden(test != nil && test?.score == nil)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Close") {
                    if let test, test.score == nil {
                        confirmEnd = true
                    } else {
                        dismiss()
                    }
                }
            }
        }
        .confirmationDialog("Discard this test and your answers?", isPresented: $confirmEnd,
                            titleVisibility: .visible) {
            Button("Discard test", role: .destructive) { dismiss() }
            Button("Keep working", role: .cancel) {}
        }
    }

    @ViewBuilder private var aiOptions: some View {
        if endpoint.isEmpty || token.isEmpty {
            Text("Connect the Cloud AI tutor in Progress to generate new questions.").foregroundStyle(.secondary)
        } else {
            VStack(alignment: .leading, spacing: 10) {
                if generating {
                    ProgressView("Writing questions for \(study.subject)…")
                } else {
                    Button("Generate 3 AI questions") {
                        generationError = nil
                        generating = true
                    }.buttonStyle(.borderedProminent)
                }
                Text("New questions are available until you close this page.").font(.footnote)
                if let generationError {
                    Label(generationError, systemImage: "exclamationmark.triangle")
                }
            }
            .task(id: generating) {
                guard generating else { return }
                defer { generating = false }
                do {
                    guard let request = study.randomTestRequest else { throw CloudStudyError.invalidContent }
                    let batch = try await CloudStudyClient(endpoint: endpoint).generate(request, token: token)
                    try Task.checkCancellation()
                    let questions = try study.practiceQuestions(batch, for: request, excluding: generated)
                    generated.append(contentsOf: questions)
                } catch {
                    if !Task.isCancelled { generationError = error.localizedDescription }
                }
            }
        }
    }

    private func setup(pool: [Problem]) -> some View {
        let available = pool.count
        let count = source.questionCount(selected: selectedCount, available: available)
        return VStack(alignment: .leading, spacing: 18) {
            Label(study.subject, systemImage: "shuffle").font(.title2.bold())
            Text("\(available) questions available").foregroundStyle(.secondary)
            Picker("Number of questions", selection: Binding(get: { count }, set: { selectedCount = $0 })) {
                ForEach(1...available, id: \.self) { number in
                    Text("\(number)").tag(number)
                }
            }.pickerStyle(.wheel).panel()
            Text("Questions are drawn at random without repeats. Submit to see your score and explanations. Closing the test clears your results.")
                .foregroundStyle(.secondary)
            Button("Start test") {
                test = RandomTest.draw(count: count, from: pool)
            }.primaryAction().disabled(generating)
        }
    }

    @ViewBuilder private func question(_ session: RandomTest) -> some View {
        let item = session.questions[index]
        let total = session.questions.count
        let answered = session.responses.count
        Text("Question \(index + 1) of \(total)").font(.headline)
        ProgressView(value: Double(answered), total: Double(total)) {
            Text("\(answered) answered").font(.subheadline)
        }
        Text(item.question).font(.title2.bold())
        ForEach(item.choices.indices, id: \.self) { choice in
            let selected = session.responses[item.id] == choice
            Button { test?.answer(at: index, choice: choice) } label: {
                HStack {
                    Text(item.choices[choice]).font(.headline)
                    Spacer()
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(Color.accentColor).accessibilityHidden(true)
                }.panel()
            }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
        }
        HStack {
            Button("Previous") { index -= 1 }.buttonStyle(.bordered).disabled(index == 0)
            Spacer()
            if index + 1 < total {
                Button("Next") { index += 1 }.primaryAction()
            } else if let missing = session.questions.firstIndex(where: { session.responses[$0.id] == nil }),
                      missing != index {
                Button("Go to unanswered") { index = missing }.primaryAction()
            } else {
                Button("Submit test") { test?.submit() }.primaryAction().disabled(answered < total)
            }
        }
    }

    @ViewBuilder private func results(_ session: RandomTest, score: Int) -> some View {
        Text("\(score) of \(session.questions.count) correct").font(.largeTitle.bold())
        Button("Create another test") {
            index = 0
            test = nil
        }.primaryAction()
        ForEach(session.questions) { item in
            AnswerReview(problem: item, response: session.responses[item.id])
        }
    }
}

private struct AnswerReview: View {
    let problem: Problem
    let response: Int?

    var body: some View {
        let correct = response == problem.answer
        DisclosureGroup {
            Text("Your answer: \(response.map { problem.choices[$0] } ?? "—")")
            Text("Correct: \(problem.choices[problem.answer])").bold()
            Text(problem.why)
            if problem.randomTestSource == .competition {
                Text(problem.source).font(.footnote).foregroundStyle(.secondary)
            }
        } label: {
            Label {
                Text(problem.question)
            } icon: {
                Image(systemName: correct ? "checkmark.circle" : "xmark.circle")
                    .accessibilityLabel(correct ? "Correct" : "Incorrect")
            }
        }.panel()
    }
}

private struct ThermalDiagram: View {
    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 16) {
                ForEach([3, 7], id: \.self) { columns in
                    VStack(spacing: 6) {
                        Text("40 °C").font(.headline).multilineTextAlignment(.center)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: columns), spacing: 5) {
                            ForEach(0..<(columns * 3), id: \.self) { _ in
                                Circle().fill(.orange).frame(width: 6, height: 6)
                            }
                        }
                        .padding(8).frame(maxWidth: CGFloat(columns * 18))
                        .background(.cyan.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
                        Text(columns == 3 ? "Cup" : "Bucket").font(.caption.bold())
                    }
                }
            }.accessibilityHidden(true)
            Text("Both are at 40 °C. The bucket holds more water particles.")
                .font(.subheadline).multilineTextAlignment(.center)
        }.frame(maxWidth: .infinity).panel()
    }
}

private struct ReminderSettings: View {
    @Environment(\.scenePhase) private var phase
    @Environment(\.openURL) private var openURL
    @State private var time = Calendar.current.date(bySettingHour: 17, minute: 0, second: 0, of: Date()) ?? Date()
    @State private var scheduled: ReminderTime?
    @State private var blocked = false
    @State private var saving = false
    @State private var error = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Daily reminder", systemImage: "bell").font(.headline)
            if let scheduled {
                Text("Scheduled for \(scheduled.date.formatted(date: .omitted, time: .shortened)) each day.")
            }
            if blocked {
                Text("Notifications are off. Allow them in Settings to receive reminders.")
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            } else {
                DatePicker("Study time", selection: $time, displayedComponents: .hourAndMinute)
                Button(scheduled == nil ? "Enable reminder" : "Update reminder") {
                    saving = true
                    error = false
                    let requested = ReminderTime(time)
                    Task {
                        defer { saving = false }
                        do {
                            try await Reminders.schedule(requested)
                            scheduled = requested
                        } catch Reminders.Failure.permissionDenied {
                            blocked = true
                        } catch {
                            self.error = true
                        }
                    }
                }.disabled(scheduled == ReminderTime(time))
            }
            if scheduled != nil {
                Button("Remove reminder", role: .destructive) {
                    Reminders.cancel()
                    scheduled = nil
                    error = false
                }
            }
            if error { Text("Couldn’t save your reminder. Please try again.").font(.footnote) }
        }
        .disabled(saving)
        .task(id: phase) {
            guard phase == .active, !saving else { return }
            let pending = await Reminders.pending()
            let denied = await Reminders.denied()
            guard !Task.isCancelled, !saving else { return }
            scheduled = pending
            if let pending { time = pending.date }
            blocked = denied
        }
    }
}

private struct HeatDial: View {
    let fraction: Double
    var body: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.16), lineWidth: 7)
            Circle().trim(from: 0, to: fraction).stroke(.white, style: StrokeStyle(lineWidth: 7, lineCap: .round)).rotationEffect(.degrees(-90))
            VStack(spacing: 2) {
                Image(systemName: "thermometer.high").font(.title2).foregroundStyle(.white)
                Text("\(Int(fraction * 100))%").font(.caption.bold().monospacedDigit())
            }
        }.frame(width: 82, height: 82).accessibilityLabel("\(Int(fraction * 100)) percent of today’s work complete")
    }
}

private enum CloudAccess {
    private static let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "HeatLab.Cloud", kSecAttrAccount as String: "Gateway"]
    static func read() -> String {
        var request = query
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(request as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return "" }
        return String(decoding: data, as: UTF8.self)
    }
    static func save(_ token: String) -> Bool {
        if token.isEmpty {
            let status = SecItemDelete(query as CFDictionary)
            return status == errSecSuccess || status == errSecItemNotFound
        }
        let attributes = [kSecValueData as String: Data(token.utf8)]
        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecSuccess { return true }
        guard status == errSecItemNotFound else { return false }
        var request = query
        request[kSecValueData as String] = Data(token.utf8)
        request[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(request as CFDictionary, nil) == errSecSuccess
    }
}

/// A live countdown to the next change of questions. It calls `onElapsed` once when the change is due.
private struct RotationCountdown: View {
    let label: String
    let until: Date
    let onElapsed: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            Label {
                Text("\(label) \(countdownText(until.timeIntervalSince(context.date)))").monospacedDigit()
            } icon: {
                Image(systemName: "timer")
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .accessibilityElement(children: .combine)
        }
        .task(id: until) {
            // One second of slack so the device clock has passed the boundary before the plan is reloaded.
            let wait = until.timeIntervalSinceNow + 1
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            guard !Task.isCancelled else { return }
            onElapsed()
        }
    }
}
