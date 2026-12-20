import SwiftUI
import UserNotifications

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

private let ocean = Color(red: 0.04, green: 0.41, blue: 0.43)
private let ink = Color(red: 0.05, green: 0.16, blue: 0.24)

private extension View {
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

    private var accent: Color { scheme == .dark ? .mint : ocean }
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
                TabView(selection: $page) {
                    ForEach(Page.allCases, id: \.self) { tab in
                        NavigationStack {
                            ScrollView {
                                VStack(alignment: .leading, spacing: 18) {
                                    switch tab {
                                    case .today: dashboard
                                    case .learn: learning
                                    case .cards: flashcards
                                    case .practice: practice
                                    case .stats: progress
                                    }
                                }
                                .frame(maxWidth: 680).padding()
                                .frame(maxWidth: .infinity)
                            }
                            .background(Color(uiColor: .systemGroupedBackground))
                            .navigationTitle(tab.rawValue)
                        }
                        .tabItem { Label(tab.rawValue, systemImage: tab.icon) }
                        .tag(tab)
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
            protected = api.requiresUnlock
            if !protected && !ready { send(.load) }
        }
        .onChange(of: router.openPractice, initial: true) { _, requested in
            if requested && ready && !busy { showPractice() }
        }
        .onChange(of: phase) { _, value in
            if value == .background && api.requiresUnlock {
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

    private func showPractice() {
        page = .practice
        retry = false
        slot = data.problems.firstIndex { data.responses[$0] == nil } ?? 0
        router.openPractice = false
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
                    retry = false
                    slot = updated.problems.firstIndex { updated.responses[$0] == nil } ?? 0
                } else {
                    switch action {
                    case .reset:
                        retry = false
                        revealed = false
                        slot = 0
                        page = .today
                    case .finish: page = .cards
                    case .rate: break
                    case .answer: retry = false
                    case .load: break
                    }
                }
                if data.cards.first != updated.cards.first { revealed = false }
                if case .rate = action { revealed = false }
                data = updated
                ready = true
                if router.openPractice { showPractice() }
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

    private var dashboard: some View {
        Group {
            VStack(alignment: .leading, spacing: 14) {
                Label("HEATLAB", systemImage: "flame.fill")
                    .font(.caption.bold()).tracking(1.3).foregroundStyle(.mint)
                Text(data.currentLesson?.title ?? "Daily study").font(.largeTitle.bold())
                Text(data.completed ? "Review today’s lesson and finish your practice." : "Learn today’s concept, review flashcards and solve three problems.")
                Button(data.completed ? "Read again" : "Start lesson") { page = .learn }
                    .primaryAction().tint(.mint).foregroundStyle(ink)
            }
            .foregroundStyle(.white).padding(22).frame(maxWidth: .infinity, alignment: .leading)
            .background(LinearGradient(colors: [ink, ocean], startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: RoundedRectangle(cornerRadius: 26))
            Text("Your study plan").font(.title2.bold())
            LazyVGrid(columns: columns(248), spacing: 12) {
                tile(.learn, data.completed ? "Lesson complete" : "Read one lesson")
                tile(.cards, queue.isEmpty ? "All caught up" : "\(queue.count) to review")
                tile(.practice, "\(data.responses.count) of 3 answered")
                tile(.stats, "\(data.mistakes.count) in notebook")
            }
        }
    }

    private func tile(_ destination: Page, _ subtitle: String) -> some View {
        Button { page = destination } label: {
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
                Text(lesson.text).lineSpacing(5).panel()
                Button(data.completed ? "Review flashcards" : "Finish lesson and review") { send(.finish) }.primaryAction()
            }
            Text("Curriculum").font(.title2.bold())
            ForEach(data.lessons) { lesson in
                if lesson.completed || lesson.id == data.lessonID {
                    DisclosureGroup {
                        Text(lesson.text).padding(.top, 8)
                    } label: {
                        Label(lesson.title, systemImage: lesson.completed ? "checkmark.circle.fill" : "book")
                    }.panel()
                } else {
                    Label(lesson.title, systemImage: "book").foregroundStyle(.secondary).panel()
                }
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
            Button("Go to daily practice") { page = .practice }.primaryAction()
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
            Text("Daily problems · \(data.responses.count) of 3 answered").font(.headline)
            Picker("Problem", selection: Binding(get: { slot }, set: { slot = $0; retry = false })) {
                ForEach(data.problems.indices, id: \.self) { n in Text("\(n+1)").tag(n) }
            }.pickerStyle(.segmented)
            Text(data.lessons.first { $0.id == item.conceptID }?.title ?? "Practice").font(.subheadline).foregroundStyle(.secondary)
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

    private var progress: some View {
        Group {
            VStack(alignment: .leading, spacing: 12) {
                Text("First attempts").font(.headline)
                if data.total == 0 { Text("No attempts yet") }
                else {
                    Text("\(data.correct) of \(data.total) correct").font(.title.bold())
                    ProgressView(value: Double(data.correct), total: Double(data.total))
                }
                Text("Retries don’t change your score.").foregroundStyle(.secondary)
            }.panel()
            Text("Progress by concept").font(.title2.bold())
            ForEach(data.lessons) { lesson in
                VStack(alignment: .leading, spacing: 8) {
                    Text(lesson.title).font(.headline)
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
                    .confirmationDialog("Delete all attempts, card schedules and lesson progress?",
                                        isPresented: $confirmReset, titleVisibility: .visible) {
                        Button("Delete progress", role: .destructive) { send(.reset) }
                        Button("Cancel", role: .cancel) {}
                    }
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
