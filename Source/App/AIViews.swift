import SwiftUI

/// Makes a fresh set of AI practice questions. Answers are checked on the device and not saved.
@MainActor
struct ExtraPractice: View {
    let ai: CloudAI
    let avoid: [String]
    @State private var questions: [PracticeQuestion] = []
    @State private var index = 0
    @State private var chosen: Int?
    @State private var loading = false
    @State private var message = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Extra practice").font(.title2.bold())
            Text("AI writes three new questions from the lesson. Needs internet. Scores here are not saved.")
                .font(.subheadline).foregroundStyle(.secondary)
            if questions.isEmpty || index >= questions.count {
                if index >= questions.count, !questions.isEmpty {
                    Label("Set complete", systemImage: "checkmark.seal.fill").font(.headline)
                }
                Button(loading ? "Making questions…" : "Make 3 new questions") { make() }
                    .primaryAction().disabled(loading)
            } else {
                let item = questions[index]
                Text("Question \(index + 1) of \(questions.count)").font(.headline).foregroundStyle(.secondary)
                Text(item.question).font(.title3.bold())
                ForEach(item.choices.indices, id: \.self) { j in
                    Button { if chosen == nil { chosen = j } } label: {
                        HStack {
                            Text(item.choices[j]).font(.headline)
                            Spacer()
                            if let picked = chosen {
                                if j == item.answer {
                                    Image(systemName: "checkmark.circle.fill").accessibilityLabel("Correct answer")
                                } else if j == picked {
                                    Image(systemName: "xmark.circle.fill").foregroundStyle(.orange)
                                        .accessibilityLabel("Your answer")
                                }
                            }
                        }.panel()
                    }.buttonStyle(.plain).disabled(chosen != nil)
                }
                if let picked = chosen {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(picked == item.answer ? "Correct!" : "Let’s look closer").font(.headline)
                        Text(item.explanation)
                    }.panel()
                    Button(index + 1 < questions.count ? "Next question" : "Finish set") {
                        index += 1
                        chosen = nil
                    }.primaryAction()
                }
            }
            if !message.isEmpty {
                Text(message).font(.footnote).foregroundStyle(.orange)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func make() {
        guard !loading else { return }
        loading = true
        message = ""
        Task {
            defer { loading = false }
            do {
                questions = try await ai.practice(avoid: avoid)
                index = 0
                chosen = nil
            } catch {
                message = aiMessage(for: error)
            }
        }
    }
}

/// Lets a learner write a test correction for a missed problem and have the AI grade it.
@MainActor
struct CorrectionView: View {
    let ai: CloudAI
    let item: Prompt
    let chosen: Int?
    let latest: Correction?
    let save: (String, Grade) async throws -> Void
    @State private var text = ""
    @State private var checking = false
    @State private var message = ""

    private let limit = 600

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Test correction").font(.headline)
            Text("Explain the right answer and why, in your own words. AI checks it.")
                .font(.subheadline).foregroundStyle(.secondary)
            if let latest {
                VStack(alignment: .leading, spacing: 6) {
                    Text(title(for: latest.verdict)).bold()
                    Text(latest.feedback)
                    Text("Last correction: \(latest.response)").font(.footnote).foregroundStyle(.secondary)
                }
            }
            TextField("Your correction", text: $text, axis: .vertical)
                .lineLimit(3...8)
                .textFieldStyle(.roundedBorder)
                .onChange(of: text) { _, value in
                    if value.count > limit { text = String(value.prefix(limit)) }
                }
            Button(checking ? "Checking…" : "Check my correction") { check() }
                .buttonStyle(.bordered)
                .disabled(checking || trimmed.isEmpty)
            if !message.isEmpty {
                Text(message).font(.footnote).foregroundStyle(.orange)
            }
        }
    }

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func title(for verdict: String) -> String {
        switch verdict {
        case "correct": "Correct correction"
        case "partial": "Partly right"
        default: "Not yet"
        }
    }

    private func check() {
        let response = trimmed
        guard !response.isEmpty else { return }
        checking = true
        message = ""
        Task {
            defer { checking = false }
            do {
                let grade = try await ai.grade(question: item.question, choices: item.choices,
                                               answer: item.answer, explanation: item.why,
                                               chosen: chosen, correction: response)
                try await save(response, grade)
                text = ""
            } catch let error as CloudAIError {
                message = aiMessage(for: error)
            } catch {
                message = "Couldn’t save your correction. Try again."
            }
        }
    }
}
