import SwiftUI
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
        WindowGroup { StudyHome().environmentObject(router) }
    }
}

private enum Page: String, CaseIterable {
    case today = "Today", learn = "Learn", cards = "Cards", practice = "Practice", stats = "Progress"
    var icon: String {
        switch self {
        case .today: "sun.max.fill"
        case .learn: "book.fill"
        case .cards: "rectangle.stack.fill"
        case .practice: "pencil.line"
        case .stats: "chart.bar.fill"
        }
    }
}

private let ocean = Color(red: 0.66, green: 0.23, blue: 0.10)
private let ink = Color(red: 0.12, green: 0.13, blue: 0.18)
private let heat = Color(red: 1, green: 0.70, blue: 0.28)

extension View {
    func panel() -> some View {
        self.frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22))
    }

    func primaryAction() -> some View {
        self.buttonStyle(.borderedProminent).controlSize(.large)
            .buttonBorderShape(.roundedRectangle(radius: 15))
    }
}

@MainActor
private struct StudyHome: View {
    @Environment(\.scenePhase) private var phase
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var size
    @State private var choosingTopic = true
    @State private var page = Page.today
    @State private var api = StudyAPI()
    @State private var ready = false
    @State private var protected = false
    @State private var confirmReset = false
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
    @State private var showWeekly = false
    @State private var weeklySlot = 0
    @State private var signedIn = false
    @State private var learners: [Learner] = []
    @State private var learnerName = ""
    @State private var deleting: Learner?
    @State private var entered = false
    @AppStorage("HeatLab.lastLearnerID") private var lastLearnerID = ""

    private var accent: Color { scheme == .dark ? heat : ocean }
    private var queue: [String] { data.cards }

    private func columns(_ minimum: CGFloat) -> [GridItem] {
        if size.isAccessibilitySize { return [GridItem(.flexible())] }
        return [GridItem(.adaptive(minimum: minimum), spacing: 12)]
    }

    var body: some View {
        Group {
            if !entered {
                TitlePage(lastLearner: learners.first { $0.id == lastLearnerID },
                          onEnter: { enter() },
                          onSignIn: { entered = true })
            } else if !signedIn {
                ProfilePicker(learners: learners, busy: busy, message: message,
                              onSignIn: { signIn($0) },
                              onCreate: { createProfile($0) },
                              onDelete: { deleting = $0 },
                              onBack: { entered = false })
            } else if !ready {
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
                    if choosingTopic {
                        Topics(study: data) {
                            page = .today
                            choosingTopic = false
                            prepareCloudIfNeeded()
                        }
                    } else {
                        studyTabs
                    }
                }
                .disabled(busy)
                .alert("HeatLab", isPresented: $failed) {
                    Button("Reload") { send(.load) }
                } message: { Text(message) }
            }
        }
        .tint(accent)
        .onAppear {
            learners = api.learners
            guard let learner = api.activeLearner else { return }
            signedIn = true
            learnerName = learner.name
            protected = api.requiresUnlock
            if !protected && !ready { send(.load) }
        }
        .onChange(of: router.openPractice, initial: true) { _, requested in
            if requested && ready && !busy { showPractice() }
        }
        .confirmationDialog("Delete this profile and all of its progress?",
                            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            titleVisibility: .visible) {
            Button("Delete profile", role: .destructive) {
                if let learner = deleting { deleteProfile(learner) }
                deleting = nil
            }
            Button("Cancel", role: .cancel) { deleting = nil }
        }
        .onChange(of: phase) { _, value in
            if value == .background && api.requiresUnlock {
                cancelCloudGeneration()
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
                NavigationStack {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            switch tab {
                            case .today: dashboard
                            case .learn: if cloudWorking { cloudPreparation } else { learning }
                            case .cards: flashcards
                            case .practice: if showWeekly { weeklyPractice } else if cloudWorking { cloudPreparation } else { practice }
                            case .stats: progress
                            }
                        }
                        .frame(maxWidth: 680).padding()
                        .frame(maxWidth: .infinity)
                    }
                    .background(Color(uiColor: .systemGroupedBackground))
                    .navigationTitle(tab.rawValue)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("Topics", systemImage: "square.grid.2x2") { choosingTopic = true }
                                .labelStyle(.titleAndIcon)
                        }
                    }
                }
                .tabItem { Label(tab.rawValue, systemImage: tab.icon) }
                .tag(tab)
            }
        }
    }

    private func showPractice() {
        choosingTopic = false
        page = .practice
        showWeekly = false
        retry = false
        slot = data.problems.firstIndex { data.responses[$0] == nil } ?? 0
        router.openPractice = false
    }

    private func signIn(_ learner: Learner) {
        lastLearnerID = learner.id
        send(.load, signingIn: learner)
    }

    /// Opens the title page's Enter action: resume the last profile used here, or choose one.
    private func enter() {
        entered = true
        if let learner = learners.first(where: { $0.id == lastLearnerID }) { signIn(learner) }
    }

    private func createProfile(_ name: String) -> Bool {
        do {
            _ = try api.createLearner(named: name)
            learners = api.learners
            message = ""
            return true
        } catch {
            message = "Couldn’t create that profile. Use a name with 1 to 40 characters."
            return false
        }
    }

    private func deleteProfile(_ learner: Learner) {
        guard !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                try await api.deleteLearner(learner)
                learners = api.learners
                message = ""
            } catch StudyError.cancelled {
                message = ""
            } catch {
                message = "Couldn’t delete the profile. Try again."
            }
        }
    }

    private func switchProfile() {
        cancelCloudGeneration()
        api.signOut()
        signedIn = false
        entered = false
        ready = false
        protected = false
        confirmReset = false
        revealed = false
        data = Study()
        learnerName = ""
        learners = api.learners
        message = ""
        failed = false
        choosingTopic = true
        page = .today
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

    @MainActor private func send(_ action: Action, signingIn learner: Learner? = nil) {
        guard !busy else { return }
        busy = true
        failed = false
        Task {
            defer { busy = false }
            do {
                let updated: Study
                if let learner { updated = try await api.signIn(learner) }
                else if ready { updated = try await api.perform(action, day: data.day) }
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
                        showWeekly = false
                        weeklySlot = 0
                        cancelCloudGeneration()
                        attemptedCloudDay = ""
                        offlineDay = ""
                        page = .today
                    case .finish: page = .cards
                    case .rate: break
                    case .answer: retry = false
                    case .load, .installDaily, .startWeekly, .answerWeekly, .submitWeekly: break
                    }
                }
                if data.cards.first != updated.cards.first { revealed = false }
                if case .rate = action { revealed = false }
                if learner != nil {
                    // A new profile starts on Topics with its own cloud and practice state.
                    signedIn = true
                    learnerName = api.activeLearner?.name ?? ""
                    choosingTopic = true
                    page = .today
                    showWeekly = false
                    weeklySlot = 0
                    retry = false
                    revealed = false
                    attemptedCloudDay = ""
                    offlineDay = ""
                    cloudMessage = ""
                    message = ""
                }
                data = updated
                ready = true
                if router.openPractice { showPractice() }
                if case .load = action, !choosingTopic { prepareCloudIfNeeded() }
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
            Text("HeatLab is creating today's lesson and practice question.").foregroundStyle(.secondary)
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
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Label("Thermodynamics", systemImage: "flame.fill").font(.headline.weight(.heavy)).foregroundStyle(heat)
                    Spacer()
                    Text("2027").font(.caption2.weight(.semibold)).tracking(1.5).foregroundStyle(.white.opacity(0.8))
                }
                HStack(alignment: .center, spacing: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Today’s lab").font(.subheadline.weight(.semibold)).foregroundStyle(heat)
                        Text(data.currentLesson?.title ?? "Daily study").font(.system(.largeTitle, design: .rounded, weight: .heavy))
                        Text(data.currentLesson?.level ?? "Foundation").font(.subheadline.weight(.medium))
                    }
                    Spacer(minLength: 0)
                    if !size.isAccessibilitySize { HeatDial(fraction: Double(data.finishedSteps) / Double(data.dailySteps)) }
                }
                Button(data.dailyFinished ? "Review lesson" : "Begin lesson") { page = .learn }
                    .primaryAction().tint(heat).foregroundStyle(ink)
            }
            .foregroundStyle(.white).padding(22).frame(maxWidth: .infinity, alignment: .leading)
            .background(LinearGradient(colors: [ink, Color(red: 0.37, green: 0.19, blue: 0.22)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 30))
            HStack(alignment: .firstTextBaseline) {
                Text("Today’s progress").font(.title2.bold())
                Spacer()
                Text("\(data.finishedSteps)/\(data.dailySteps) tasks").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            }
            ProgressView(value: Double(data.finishedSteps), total: Double(data.dailySteps)).tint(accent)
                .accessibilityLabel("Today’s progress")
            Text(data.finishedSteps == data.dailySteps ? "Daily study complete!" : "Finish the lesson and answer each of the three questions.").font(.subheadline).foregroundStyle(.secondary)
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
            Button {
                showWeekly = true
                weeklySlot = 0
                page = .practice
            } label: {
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
        }
    }

    private func tile(_ destination: Page, _ subtitle: String) -> some View {
        Button { if destination == .practice { showWeekly = false }; page = destination } label: {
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

    private var learning: some View {
        Group {
            if let lesson = data.currentLesson {
                Text(lesson.title).font(.title.bold())
                if lesson.id == "pilot" { ThermalDiagram() }
                if data.generatedLesson != nil { Label("AI-personalized lesson", systemImage: "sparkles").font(.subheadline).foregroundStyle(accent) }
                Text(data.dailyText ?? lesson.text).lineSpacing(5).panel()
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
                            Text(lesson.text).padding(.top, 8)
                        } label: { Text(lesson.title).font(.headline) }
                        if lesson.total > 0 { Text("\(lesson.level) · \(lesson.correct)/\(lesson.total) correct").font(.caption).foregroundStyle(.secondary) }
                    }
                }.panel()
            }
        }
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
            Button("Go to daily practice") { showWeekly = false; page = .practice }.primaryAction()
        }
        Text("Browse all cards").font(.headline)
        ForEach(data.cardCatalog) { card in
            DisclosureGroup(card.front) {
                Text(card.back).padding(.top, 8)
            }.panel()
        }
    }

    @ViewBuilder private var practice: some View {
        if data.problems.indices.contains(slot), let item = data.problemCatalog[data.problems[slot]] {
            let i = item.id
            let history = data.responses[i] ?? []
            let answered = !history.isEmpty && !retry
            HStack {
                Text("Daily lab • \(data.responses.count)/\(data.problems.count)").font(.headline)
                Spacer()
                Button("Weekly test") { showWeekly = true; weeklySlot = 0 }.font(.subheadline)
            }
            ProgressView(value: Double(data.responses.count), total: Double(data.problems.count))
            Picker("Problem", selection: Binding(get: { slot }, set: { slot = $0; retry = false })) {
                ForEach(data.problems.indices, id: \.self) { n in Text("\(n+1)").tag(n) }
            }.pickerStyle(.segmented)
            Text(data.lessons.first { $0.id == item.conceptID }?.title ?? "Practice").font(.subheadline).foregroundStyle(.secondary)
            HStack {
                Label(item.source == "Cloud AI" ? "AI practice" : item.source == "HeatLab" ? "Practice" : "Competition sample", systemImage: item.source == "Cloud AI" ? "sparkles" : "atom")
                Spacer()
                Text(["Foundation", "Developing", "Competition"][max(0,min(2,item.difficulty-1))])
            }.font(.caption.weight(.semibold)).foregroundStyle(accent)
            Text(item.question).font(.title2.bold())
            ForEach(item.choices.indices, id: \.self) { j in
                Button { send(.answer(i, j, history.count + 1)) } label: {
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
                    if !hit { Button("Try again") { retry = true }.buttonStyle(.bordered) }
                }.panel()
                if let next = data.problems.firstIndex(where: { data.responses[$0] == nil }) {
                    Button("Next problem") { slot = next }.primaryAction()
                } else {
                    Button("See progress") { page = .stats }.primaryAction()
                }
            }
        }
    }

    @ViewBuilder private var weeklyPractice: some View {
        Button { showWeekly = false } label: { Label("Daily practice", systemImage: "chevron.left") }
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
                        DisclosureGroup {
                            Text("Your answer: \(test.responses[id].map { problem.choices[$0] } ?? "—")")
                            Text("Correct: \(problem.choices[problem.answer])").bold()
                            Text(problem.why)
                        } label: {
                            Label(problem.question, systemImage: test.responses[id] == problem.answer ? "checkmark.circle" : "xmark.circle")
                        }.panel()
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
                Text("Answers and explanations unlock after submission.").font(.footnote).foregroundStyle(.secondary)
            }
        } else {
            Text("A fresh assessment each week draws from your completed units and competition sample questions. Your answers and score are saved.").panel()
            Button("Start this week’s test") { weeklySlot = 0; send(.startWeekly) }.primaryAction()
        }
    }

    private var progress: some View {
        Group {
            VStack(alignment: .leading, spacing: 12) {
                Label("Signed in as \(learnerName)", systemImage: "person.crop.circle.fill").font(.headline)
                Button("Switch profile") { switchProfile() }
                Text("Each profile keeps its own lessons, cards, scores and notebook.").font(.footnote).foregroundStyle(.secondary)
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
                Button("Reset this profile’s progress", role: .destructive) { confirmReset = true }
                    .confirmationDialog("Delete this profile’s attempts, card schedules and lesson progress?",
                                        isPresented: $confirmReset, titleVisibility: .visible) {
                        Button("Delete progress", role: .destructive) { send(.reset) }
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
            Text("Mistake notebook").font(.title2.bold())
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

private struct TitlePage: View {
    let lastLearner: Learner?
    let onEnter: () -> Void
    let onSignIn: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                Spacer(minLength: 48)
                Image(systemName: "flame.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(heat)
                    .accessibilityHidden(true)
                VStack(spacing: 8) {
                    Text("HeatLab").font(.system(.largeTitle, design: .rounded, weight: .heavy))
                    Text("Science Olympiad thermodynamics, one day at a time.")
                        .font(.title3).multilineTextAlignment(.center).foregroundStyle(.secondary)
                }
                VStack(spacing: 14) {
                    Button(action: onEnter) {
                        Label(lastLearner.map { "Enter as \($0.name)" } ?? "Enter HeatLab", systemImage: "arrow.right.circle.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .primaryAction()
                    Button(action: onSignIn) {
                        Label("Sign in or create profile", systemImage: "person.crop.circle.badge.plus")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered).controlSize(.large)
                }
                .frame(maxWidth: 420)
                Text("Profiles stay on this device. Each keeps its own lessons, cards, scores and notebook.")
                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .padding()
            .frame(maxWidth: .infinity)
        }
        .background(Color(uiColor: .systemGroupedBackground))
    }
}

private struct ProfilePicker: View {
    let learners: [Learner]
    let busy: Bool
    let message: String
    let onSignIn: (Learner) -> Void
    let onCreate: (String) -> Bool
    let onDelete: (Learner) -> Void
    let onBack: () -> Void
    @State private var name = ""

    private var canCreate: Bool {
        !busy && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Button(action: onBack) { Label("Back", systemImage: "chevron.left") }
                    .disabled(busy)
                Text("Who is studying?").font(.largeTitle.bold())
                Text("Choose a profile to sign in. Each profile keeps its own lessons, cards, scores and notebook.")
                    .foregroundStyle(.secondary)
                if !message.isEmpty {
                    Text(message).font(.footnote).foregroundStyle(.red)
                }
                ForEach(learners) { learner in
                    HStack(spacing: 12) {
                        Button { onSignIn(learner) } label: {
                            Label(learner.name, systemImage: "person.crop.circle.fill")
                                .font(.title3.weight(.semibold))
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                        .disabled(busy)
                        Button(role: .destructive) { onDelete(learner) } label: {
                            Image(systemName: "trash")
                        }
                        .accessibilityLabel("Delete \(learner.name)")
                        .disabled(busy)
                    }
                    .panel()
                }
                VStack(alignment: .leading, spacing: 12) {
                    Text("Add profile").font(.headline)
                    TextField("Name", text: $name)
                        .textFieldStyle(.roundedBorder)
                        .submitLabel(.done)
                    Button("Create profile") {
                        if onCreate(name) { name = "" }
                    }
                    .primaryAction()
                    .disabled(!canCreate)
                }
                .panel()
            }
            .frame(maxWidth: 680)
            .padding()
            .frame(maxWidth: .infinity)
        }
        .background(Color(uiColor: .systemGroupedBackground))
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
            Circle().trim(from: 0, to: fraction).stroke(heat, style: StrokeStyle(lineWidth: 7, lineCap: .round)).rotationEffect(.degrees(-90))
            VStack(spacing: 2) {
                Image(systemName: "thermometer.high").font(.title2).foregroundStyle(heat)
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
