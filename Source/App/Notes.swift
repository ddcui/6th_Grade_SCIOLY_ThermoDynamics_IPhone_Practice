import SwiftUI
import UIKit

struct EventNotes: View {
    let api: StudyAPI
    let event: String
    @Environment(\.dismiss) private var dismiss
    @State private var notes: [StudyNote] = []
    @State private var search = ""
    @State private var editing: StudyNote?
    @State private var deleting: StudyNote?
    @State private var loading = true
    @State private var failed = false

    var body: some View {
        NavigationStack {
            List {
                Section(event) {
                    ForEach(notes.filter { $0.matches(search) }) { note in
                        Button {
                            editing = note
                        } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(note.displayTitle).font(.headline).lineLimit(2)
                                Text(note.text.isEmpty ? "No text" : note.text)
                                    .font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .swipeActions(allowsFullSwipe: false) {
                            Button("Delete", role: .destructive) { deleting = note }
                        }
                        .contextMenu {
                            Button("Delete", systemImage: "trash", role: .destructive) { deleting = note }
                        }
                    }
                }
            }
            .overlay {
                if loading {
                    ProgressView("Opening notes…")
                } else if notes.isEmpty {
                    ContentUnavailableView {
                        Label("No notes yet", systemImage: "note.text")
                    } description: {
                        Text("Write down a formula, a lab observation or a question for \(event).")
                    } actions: {
                        Button("New note") { editing = StudyNote() }.buttonStyle(.borderedProminent)
                    }
                } else if !notes.contains(where: { $0.matches(search) }) {
                    ContentUnavailableView.search(text: search)
                }
            }
            .navigationTitle("Notes")
            .searchable(text: $search, prompt: "Search titles and text")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button("New note", systemImage: "square.and.pencil") { editing = StudyNote() }
                }
            }
            .task { await load() }
            .fullScreenCover(item: $editing, onDismiss: {
                search = ""
                Task { await load() }
            }) { note in
                NoteEditor(api: api, original: note)
            }
            .alert("Couldn’t update notes", isPresented: $failed) {
                Button("Reload") { Task { await load() } }
                Button("Close", role: .cancel) { dismiss() }
            }
            .alert("Delete this note?", isPresented: Binding(
                get: { deleting != nil }, set: { if !$0 { deleting = nil } }
            ), presenting: deleting) { note in
                Button("Delete", role: .destructive) {
                    Task {
                        do {
                            try await api.deleteNote(note.id)
                            notes.removeAll { $0.id == note.id }
                        } catch { failed = true }
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: { note in
                Text("“\(note.displayTitle)” will be permanently deleted.")
            }
        }
    }

    private func load() async {
        loading = true
        defer { loading = false }
        do { notes = try await api.notes() }
        catch { failed = true }
    }
}

private struct NoteEditor: View {
    let api: StudyAPI
    let original: StudyNote
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var draft: StudyNote
    @State private var saved: StudyNote
    @State private var textView = UITextView()
    @State private var saving = false
    @State private var failed = false
    @State private var closing = false
    @State private var deleted = false
    @State private var confirmDelete = false
    @State private var deleteFailed = false
    @FocusState private var titleFocused: Bool

    init(api: StudyAPI, original: StudyNote) {
        self.api = api
        self.original = original
        _draft = State(initialValue: original)
        _saved = State(initialValue: original)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 10) {
                TextField("Note title", text: $draft.title)
                    .font(.title2.bold()).focused($titleFocused)
                    .onSubmit { textView.becomeFirstResponder() }
                HStack(spacing: 0) {
                    Button("Undo", systemImage: "arrow.uturn.backward") { textView.undoManager?.undo() }
                    Button("Redo", systemImage: "arrow.uturn.forward") { textView.undoManager?.redo() }
                    Divider().frame(height: 22)
                    Button("Bold", systemImage: "bold") { format { textView.toggleBoldface(nil) } }
                    Button("Italic", systemImage: "italic") { format { textView.toggleItalics(nil) } }
                    Button("Underline", systemImage: "underline") { format { textView.toggleUnderline(nil) } }
                }
                .labelStyle(.iconOnly)
                .buttonStyle(NoteToolStyle())
                .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                NoteTextView(view: textView, note: $draft)
                if failed {
                    Button("Couldn’t save on this device. Retry") { Task { await save() } }
                } else {
                    Text(saving || draft != saved ? "Saving…" : draft == original && draft == StudyNote(id: original.id)
                         ? "New note" : "Saved on this device")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal).padding(.bottom, 8)
            .navigationTitle("Edit note").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    ShareLink(item: draft.displayTitle + "\n\n" + draft.text) {
                        Label("Share text copy", systemImage: "square.and.arrow.up")
                    }
                }
                ToolbarItem(placement: .bottomBar) {
                    Button("Delete note", systemImage: "trash", role: .destructive) { confirmDelete = true }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        textView.endEditing(true)
                        titleFocused = false
                        closing = true
                        Task { await save() }
                    }
                }
            }
            .alert("Delete this note?", isPresented: $confirmDelete) {
                Button("Delete", role: .destructive) { Task { await remove() } }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("“\(draft.displayTitle)” will be permanently deleted.")
            }
            .alert("Couldn’t delete note", isPresented: $deleteFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("The note is still saved on this device. Try again.")
            }
            .disabled(closing)
            .onAppear { titleFocused = original.title.isEmpty && original.text.isEmpty }
            .task(id: draft) {
                guard draft != saved else { return }
                do { try await Task.sleep(for: .milliseconds(350)) }
                catch { return }
                await save()
            }
            .onChange(of: phase) { _, value in
                if value == .inactive { Task { await save() } }
            }
        }
    }

    private func format(_ apply: () -> Void) {
        textView.becomeFirstResponder()
        apply()
        // Attribute-only changes can leave the plain text unchanged.
        textView.delegate?.textViewDidChange?(textView)
    }

    @MainActor
    private func save() async {
        guard !saving, !deleted else { return }
        saving = true
        defer { saving = false }
        failed = false
        do {
            while draft != saved {
                let snapshot = draft
                try await api.saveNote(snapshot)
                saved = snapshot
            }
            if closing { dismiss() }
        } catch {
            closing = false
            failed = true
        }
    }

    @MainActor
    private func remove() async {
        // Block autosaves first so a pending edit cannot recreate the note.
        deleted = true
        closing = true
        textView.endEditing(true)
        do {
            try await api.deleteNote(original.id)
            dismiss()
        } catch {
            deleted = false
            closing = false
            deleteFailed = true
        }
    }
}

private struct NoteToolStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.frame(maxWidth: .infinity, minHeight: 44)
            .background(configuration.isPressed ? Color.secondary.opacity(0.2) : .clear)
    }
}

private struct NoteTextView: UIViewRepresentable {
    let view: UITextView
    @Binding var note: StudyNote

    func makeCoordinator() -> Coordinator { Coordinator(note: $note) }

    func makeUIView(context: Context) -> UITextView {
        view.allowsEditingTextAttributes = true
        view.adjustsFontForContentSizeCategory = true
        view.textContainer.lineFragmentPadding = 0
        // Rounded body text matches the rest of the app. Bold and italic keep that design.
        let bodyFont = UIFont.preferredFont(forTextStyle: .body)
        let font = bodyFont.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: 0) } ?? bodyFont
        let base: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.label]
        let content = NSMutableAttributedString(string: note.text, attributes: base)
        for style in note.styles where Range(style.range, in: note.text) != nil {
            var traits: UIFontDescriptor.SymbolicTraits = []
            if style.bold { traits.insert(.traitBold) }
            if style.italic { traits.insert(.traitItalic) }
            if let descriptor = font.fontDescriptor.withSymbolicTraits(traits) {
                content.addAttribute(.font, value: UIFont(descriptor: descriptor, size: 0), range: style.range)
            }
            if style.underline {
                content.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: style.range)
            }
        }
        view.attributedText = content
        view.typingAttributes = base
        view.delegate = context.coordinator
        return view
    }

    func updateUIView(_ uiView: UITextView, context: Context) {
        // UIKit owns selection and undo history throughout this editor session.
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        @Binding var note: StudyNote

        init(note: Binding<StudyNote>) { _note = note }

        func textViewDidChange(_ textView: UITextView) {
            let content = textView.textStorage
            var styles: [StudyNote.Style] = []
            content.enumerateAttributes(in: NSRange(location: 0, length: content.length)) { attributes, range, _ in
                let font = attributes[.font] as? UIFont
                let traits = font?.fontDescriptor.symbolicTraits ?? []
                let bold = traits.contains(.traitBold)
                let italic = traits.contains(.traitItalic)
                let underline = (attributes[.underlineStyle] as? Int ?? 0) != 0
                if bold || italic || underline {
                    styles.append(.init(range: range, bold: bold, italic: italic, underline: underline))
                }
            }
            note = StudyNote(id: note.id, title: note.title, text: content.string, styles: styles)
        }
    }
}
