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
                                Text(note.displayTitle).font(.headline)
                                Text(note.text.isEmpty ? "No text" : note.text)
                                    .font(.subheadline).foregroundStyle(.secondary)
                                Text(wordCountText(note.wordCount)).font(.footnote).foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .swipeActions(allowsFullSwipe: false) {
                            Button("Delete", role: .destructive) { deleting = note }
                            Button("Duplicate") { duplicate(note) }.tint(.indigo)
                        }
                        .contextMenu {
                            Button("Duplicate", systemImage: "plus.square.on.square") { duplicate(note) }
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

    /// The copy keeps the text and formatting. It is saved as a new note, so it appears first in the list.
    private func duplicate(_ note: StudyNote) {
        let copy = StudyNote(title: "Copy of \(note.displayTitle)", text: note.text, styles: note.styles, blocks: note.blocks)
        Task {
            do {
                try await api.saveNote(copy)
                notes.insert(copy, at: 0)
            } catch { failed = true }
        }
    }

    private func wordCountText(_ count: Int) -> String {
        count == 1 ? "1 word" : "\(count) words"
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
                // The title wraps onto up to four lines. A line break moves the cursor to the body.
                TextField("Note title", text: $draft.title, axis: .vertical)
                    .lineLimit(1...4)
                    .font(.title2.bold()).focused($titleFocused)
                    .submitLabel(.next)
                    .onChange(of: draft.title) { _, value in
                        guard value.contains("\n") else { return }
                        draft.title = value.components(separatedBy: .newlines).joined(separator: " ")
                        titleFocused = false
                        textView.becomeFirstResponder()
                    }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 0) {
                        Button("Undo", systemImage: "arrow.uturn.backward") { textView.undoManager?.undo() }
                        Button("Redo", systemImage: "arrow.uturn.forward") { textView.undoManager?.redo() }
                        Divider().frame(height: 22)
                        Menu {
                            Button("Normal text") { setBlock(nil) }
                            Button("Heading") { setBlock(.heading1) }
                            Button("Subheading") { setBlock(.heading2) }
                        } label: {
                            Label("Text style", systemImage: "textformat.size")
                                .frame(minWidth: 44, minHeight: 44)
                        }
                        Button("Bulleted list", systemImage: "list.bullet") { toggleBlock(.bullet) }
                        Button("Numbered list", systemImage: "list.number") { toggleBlock(.numbered) }
                        Divider().frame(height: 22)
                        Button("Bold", systemImage: "bold") { format { textView.toggleBoldface(nil) } }
                        Button("Italic", systemImage: "italic") { format { textView.toggleItalics(nil) } }
                        Button("Underline", systemImage: "underline") { format { textView.toggleUnderline(nil) } }
                        Button("Strikethrough", systemImage: "strikethrough") {
                            format { NoteFormatting.toggleStrikethrough(in: textView) }
                        }
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(NoteToolStyle())
                    .padding(.horizontal, 4)
                }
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

    private func setBlock(_ kind: StudyNote.Block.Kind?) {
        textView.becomeFirstResponder()
        NoteFormatting.setKind(kind, in: textView, range: textView.selectedRange)
    }

    private func toggleBlock(_ kind: StudyNote.Block.Kind) {
        textView.becomeFirstResponder()
        let current = NoteFormatting.currentKind(in: textView, range: textView.selectedRange)
        NoteFormatting.setKind(current == kind ? nil : kind, in: textView, range: textView.selectedRange)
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
        configuration.label.frame(minWidth: 44, minHeight: 44)
            .background(configuration.isPressed ? Color.secondary.opacity(0.2) : .clear)
    }
}

private extension NSAttributedString.Key {
    /// The paragraph's block kind (a StudyNote.Block.Kind raw value). List markers are derived from it.
    static let noteBlock = NSAttributedString.Key("HeatLab.noteBlock")
}

/// Formatting for the note editor. Block kinds live on each paragraph as the noteBlock attribute, and
/// list markers and fonts are derived from them, so the editor and the saved note always match.
@MainActor
private enum NoteFormatting {
    typealias Kind = StudyNote.Block.Kind

    static func makeFont(_ kind: Kind?, bold: Bool, italic: Bool) -> UIFont {
        let textStyle: UIFont.TextStyle
        switch kind {
        case .heading1: textStyle = .title2
        case .heading2: textStyle = .title3
        default: textStyle = .body
        }
        let base = UIFont.preferredFont(forTextStyle: textStyle).fontDescriptor
        let rounded = base.withDesign(.rounded) ?? base
        var traits: UIFontDescriptor.SymbolicTraits = []
        if bold || kind == .heading1 || kind == .heading2 { traits.insert(.traitBold) }
        if italic { traits.insert(.traitItalic) }
        return UIFont(descriptor: rounded.withSymbolicTraits(traits) ?? rounded, size: 0)
    }

    static func traits(_ font: UIFont?) -> (bold: Bool, italic: Bool) {
        let symbolic = font?.fontDescriptor.symbolicTraits ?? []
        return (symbolic.contains(.traitBold), symbolic.contains(.traitItalic))
    }

    static func blockKind(_ attributes: [NSAttributedString.Key: Any]) -> Kind? {
        (attributes[.noteBlock] as? String).flatMap(Kind.init(rawValue:))
    }

    static func blockKind(at index: Int, in text: NSAttributedString) -> Kind? {
        guard index >= 0, index < text.length else { return nil }
        return blockKind(text.attributes(at: index, effectiveRange: nil))
    }

    /// The kind of the paragraph holding `range`. An empty paragraph takes the kind typed next.
    static func currentKind(in textView: UITextView, range: NSRange) -> Kind? {
        let storage = textView.textStorage
        let paragraph = (storage.string as NSString).paragraphRange(for: range)
        if paragraph.length > 0 { return blockKind(at: paragraph.location, in: storage) }
        return blockKind(textView.typingAttributes)
    }

    static func paragraphStyle(_ kind: Kind?) -> NSMutableParagraphStyle {
        let style = NSMutableParagraphStyle()
        if kind == .bullet || kind == .numbered {
            style.firstLineHeadIndent = 0
            style.headIndent = 28
            style.tabStops = [NSTextTab(textAlignment: .left, location: 28)]
        }
        return style
    }

    /// Keeps bold and italic when a paragraph changes kind. Heading bold goes away with the heading.
    static func retarget(_ font: UIFont?, from old: Kind?, to new: Kind?) -> UIFont {
        let current = traits(font)
        let wasHeading = old == .heading1 || old == .heading2
        let isHeading = new == .heading1 || new == .heading2
        let bold = current.bold && (!wasHeading || isHeading)
        return makeFont(new, bold: bold, italic: current.italic)
    }

    /// Sets the kind of every paragraph touched by `range`, then updates the list markers.
    static func setKind(_ kind: Kind?, in textView: UITextView, range: NSRange) {
        let storage = textView.textStorage
        let paragraphs = (storage.string as NSString).paragraphRange(for: range)
        var runs: [(range: NSRange, font: UIFont?, old: Kind?)] = []
        storage.enumerateAttributes(in: paragraphs) { attributes, run, _ in
            runs.append((run, attributes[.font] as? UIFont, blockKind(attributes)))
        }
        storage.beginEditing()
        for run in runs {
            storage.addAttribute(.font, value: retarget(run.font, from: run.old, to: kind), range: run.range)
        }
        if let kind {
            storage.addAttribute(.noteBlock, value: kind.rawValue, range: paragraphs)
        } else {
            storage.removeAttribute(.noteBlock, range: paragraphs)
        }
        storage.endEditing()
        // Text typed at a caret, or in an empty paragraph, takes the new kind too.
        if range.length == 0 || paragraphs.length == 0 {
            let oldTyping = blockKind(textView.typingAttributes)
            var typing = textView.typingAttributes
            typing[.noteBlock] = kind?.rawValue
            typing[.font] = retarget(typing[.font] as? UIFont, from: oldTyping, to: kind)
            typing[.paragraphStyle] = paragraphStyle(kind)
            textView.typingAttributes = typing
        }
        textView.delegate?.textViewDidChange?(textView)
    }

    /// Gives each numbered paragraph in a run one shared list, so the numbers continue. Bullets need no sharing.
    static func relist(_ text: NSMutableAttributedString) {
        let string = text.string as NSString
        var location = 0
        var previous: Kind?
        var numbered: NSTextList?
        text.beginEditing()
        while location < string.length {
            let paragraph = string.paragraphRange(for: NSRange(location: location, length: 0))
            let kind = blockKind(at: paragraph.location, in: text)
            let style = paragraphStyle(kind)
            switch kind {
            case .bullet:
                style.textLists = [NSTextList(markerFormat: .disc, options: 0)]
            case .numbered:
                let list = (previous == .numbered ? numbered : nil) ?? NSTextList(markerFormat: .decimal, options: 0)
                numbered = list
                style.textLists = [list]
            default:
                break
            }
            text.addAttribute(.paragraphStyle, value: style, range: paragraph)
            previous = kind
            location = NSMaxRange(paragraph)
        }
        text.endEditing()
    }

    /// The blocks of a text, one per paragraph that has a kind.
    static func blocks(in text: NSAttributedString) -> [StudyNote.Block] {
        let string = text.string as NSString
        var blocks: [StudyNote.Block] = []
        var location = 0
        while location < string.length {
            let paragraph = string.paragraphRange(for: NSRange(location: location, length: 0))
            if let kind = blockKind(at: paragraph.location, in: text) {
                blocks.append(.init(range: paragraph, kind: kind))
            }
            location = NSMaxRange(paragraph)
        }
        return blocks
    }

    static func toggleStrikethrough(in textView: UITextView) {
        let range = textView.selectedRange
        if range.length == 0 {
            if textView.typingAttributes[.strikethroughStyle] == nil {
                textView.typingAttributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
            } else {
                textView.typingAttributes.removeValue(forKey: .strikethroughStyle)
            }
            return
        }
        let storage = textView.textStorage
        if (storage.attribute(.strikethroughStyle, at: range.location, effectiveRange: nil) as? Int ?? 0) != 0 {
            storage.removeAttribute(.strikethroughStyle, range: range)
        } else {
            storage.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: range)
        }
    }

    /// Applies a saved note's text, paragraph kinds and run styles to an editor's text.
    static func load(_ note: StudyNote, into content: NSMutableAttributedString) {
        for block in note.blocks where Range(block.range, in: note.text) != nil {
            let attributes: [NSAttributedString.Key: Any] = [
                .noteBlock: block.kind.rawValue,
                .font: makeFont(block.kind, bold: false, italic: false)
            ]
            content.addAttributes(attributes, range: block.range)
        }
        for style in note.styles where Range(style.range, in: note.text) != nil {
            var runs: [(range: NSRange, kind: Kind?)] = []
            content.enumerateAttributes(in: style.range) { attributes, run, _ in
                runs.append((run, blockKind(attributes)))
            }
            for run in runs {
                content.addAttribute(.font, value: makeFont(run.kind, bold: style.bold, italic: style.italic), range: run.range)
            }
            if style.underline {
                content.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: style.range)
            }
            if style.strike {
                content.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: style.range)
            }
        }
        relist(content)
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
        let base: [NSAttributedString.Key: Any] = [
            .font: NoteFormatting.makeFont(nil, bold: false, italic: false),
            .foregroundColor: UIColor.label
        ]
        let content = NSMutableAttributedString(string: note.text, attributes: base)
        NoteFormatting.load(note, into: content)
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

        func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
            guard text == "\n", range.length == 0 else { return true }
            let storage = textView.textStorage
            let paragraph = (storage.string as NSString).paragraphRange(for: range)
            guard let kind = NoteFormatting.currentKind(in: textView, range: range),
                  kind == .bullet || kind == .numbered else { return true }
            let body = (storage.string as NSString).substring(with: paragraph).trimmingCharacters(in: .newlines)
            guard body.isEmpty else { return true }
            // Return on an empty list item ends the list, as in Google Docs.
            NoteFormatting.setKind(nil, in: textView, range: range)
            return false
        }

        func textViewDidChange(_ textView: UITextView) {
            let content = textView.textStorage
            NoteFormatting.relist(content)
            var styles: [StudyNote.Style] = []
            content.enumerateAttributes(in: NSRange(location: 0, length: content.length)) { attributes, range, _ in
                let traits = NoteFormatting.traits(attributes[.font] as? UIFont)
                let kind = NoteFormatting.blockKind(attributes)
                // Headings are bold by design, so their bold is not saved as a style.
                let heading = kind == .heading1 || kind == .heading2
                let bold = traits.bold && !heading
                let underline = (attributes[.underlineStyle] as? Int ?? 0) != 0
                let strike = (attributes[.strikethroughStyle] as? Int ?? 0) != 0
                if bold || traits.italic || underline || strike {
                    styles.append(.init(range: range, bold: bold, italic: traits.italic, underline: underline, strike: strike))
                }
            }
            note = StudyNote(id: note.id, title: note.title, text: content.string, styles: styles,
                             blocks: NoteFormatting.blocks(in: content))
        }
    }
}
