import SwiftUI

@main
struct HeatLabApp: App {
    var body: some Scene {
        WindowGroup { StartupView() }
    }
}

private struct StartupView: View {
    @State private var database: Database?
    @State private var count = 0
    @State private var failed = false
    @State private var request = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                if failed {
                    Text("Couldn’t open your study data. Please try again.")
                    Button("Try again") { request += 1 }
                } else if database != nil {
                    Image(systemName: "thermometer.medium")
                        .font(.largeTitle).foregroundStyle(.orange)
                    Text("Thermodynamics").font(.title.bold())
                    Text(count == 0 ? "No lessons installed yet." : "Lessons available: \(count)")
                } else {
                    ProgressView("Opening study data…")
                }
            }
            .padding()
            .navigationTitle("HeatLab")
        }
        .task(id: request) {
            failed = false
            do {
                let store = try await Task.detached { try Database.open() }.value
                count = try await store.conceptCount()
                database = store
            } catch {
                failed = true
            }
        }
    }
}
