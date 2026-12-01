import SwiftUI

/// "Take a note": the source on top, your words underneath.
struct NoteSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(Style.self) private var style
    @Environment(\.dismiss) private var dismiss
    let draft: NoteDraft
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        let book = model.book(draft.bookID)
        VStack(alignment: .leading, spacing: 16) {
            SheetHeader(title: draft.editing == nil ? "Take a note" : "Edit note")
            VStack(alignment: .leading, spacing: 6) {
                Text(book?.title ?? draft.editing?.bookTitle ?? "").font(.footnote).foregroundStyle(style.p.muted)
                Text(draft.quote).font(.body.weight(.semibold)).foregroundStyle(style.p.muted).lineLimit(6)
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(style.p.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(style.p.line))
            ZStack(alignment: .topLeading) {
                if text.isEmpty {
                    Text("What do you want to remember?").font(.body).foregroundStyle(style.p.muted)
                        .padding(.horizontal, 16).padding(.vertical, 14).allowsHitTesting(false)
                }
                TextEditor(text: $text)
                    .font(.body).foregroundStyle(style.p.ink)
                    .scrollContentBackground(.hidden)
                    .padding(.horizontal, 11).padding(.vertical, 6)
                    .focused($focused)
                    .accessibilityLabel("Your note")
            }
            .frame(minHeight: 140)
            .background(style.p.bg, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(style.p.line2))
            PrimaryButton(title: draft.editing == nil ? "Save with this source" : "Save changes",
                          disabled: text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) {
                model.saveNote(draft, body: text); dismiss()
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16).padding(.top, 8)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(style.p.surface2)
        .onAppear { text = draft.editing?.note ?? ""; focused = true }
    }
}

/// "Paste text": an article, chapter or transcript.
struct PasteSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(Style.self) private var style
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var text = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SheetHeader(title: "Paste text")
            TextField("Title", text: $title)
                .font(.body).foregroundStyle(style.p.ink)
                .padding(.horizontal, 16).frame(minHeight: 50)
                .background(style.p.bg, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(style.p.line2))
            ZStack(alignment: .topLeading) {
                if text.isEmpty {
                    Text("Paste an article, a chapter, a transcript…").font(.body).foregroundStyle(style.p.muted)
                        .padding(.horizontal, 16).padding(.vertical, 14).allowsHitTesting(false)
                }
                TextEditor(text: $text).font(.body).foregroundStyle(style.p.ink)
                    .scrollContentBackground(.hidden).padding(.horizontal, 11).padding(.vertical, 6)
                    .accessibilityLabel("Text")
            }
            .frame(minHeight: 220)
            .background(style.p.bg, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(style.p.line2))
            Button {
                if let s = UIPasteboard.general.string { text = s }
            } label: {
                HStack(spacing: 8) { Icon(.clip, .md); Text("Paste from clipboard") }
                    .font(.subheadline).foregroundStyle(style.p.muted).frame(minHeight: 44)
            }
            .buttonStyle(.press)
            PrimaryButton(title: "Add to library", disabled: text.trimmingCharacters(in: .whitespacesAndNewlines).count < 40) {
                model.addPasted(title: title.trimmingCharacters(in: .whitespacesAndNewlines), text: text); dismiss()
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16).padding(.top, 8)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(style.p.surface2)
    }
}

/// Reading style: size, background, font, weight, spacing. The page stays visible and live.
struct StyleSheet: View {
    @Environment(Style.self) private var style
    private static let height: CGFloat = 430

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: "Reading style")
            StyleControls()
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16).padding(.top, 8)
        .presentationDetents([.height(Self.height)])
        .presentationBackgroundInteraction(.enabled(upThrough: .height(Self.height)))
        .presentationDragIndicator(.visible)
        .presentationBackground(style.p.surface2)
    }
}

/// The reading-style rows, shared by the Aa sheet and Settings.
struct StyleControls: View {
    @Environment(Style.self) private var style
    /// Settings draws these inside a card, so the first row needs no rule above it.
    var ruleOnTop = true

    var body: some View {
        @Bindable var style = style
        VStack(spacing: 0) {
            row("Size", rule: ruleOnTop) {
                HStack(spacing: 0) {
                    stepButton("Smaller text", fontSize: 13, enabled: style.size > Style.sizes.lowerBound) { style.size -= 2 }
                    Text("\(Int(style.size))").font(.subheadline.weight(.semibold)).monospacedDigit().frame(minWidth: 40)
                        .foregroundStyle(style.p.ink).accessibilityLabel("Text size \(Int(style.size))")
                    stepButton("Larger text", fontSize: 19, enabled: style.size < Style.sizes.upperBound) { style.size += 2 }
                }
                .padding(4).background(style.p.surface3, in: Capsule()).overlay(Capsule().strokeBorder(style.p.line2))
            }
            VStack(alignment: .leading, spacing: 12) {
                Text("Background").font(.body).foregroundStyle(style.p.muted)
                HStack {
                    ForEach(ReadingTheme.allCases) { t in
                        Button { withAnimation(.snappy(duration: 0.25)) { style.theme = t }; Haptics.tap() } label: {
                            VStack(spacing: 8) {
                                Text("Aa").font(.system(size: 17, weight: .semibold, design: style.font.design))
                                    .foregroundStyle(t.palette.ink)
                                    .frame(width: 52, height: 52)
                                    .background(t.palette.bg, in: Circle())
                                    .overlay(Circle().strokeBorder(Color.gray.opacity(0.35)))
                                    .padding(4)
                                    .overlay(Circle().strokeBorder(style.theme == t ? style.p.ink : .clear, lineWidth: 2))
                                Text(t.label).font(.footnote.weight(style.theme == t ? .semibold : .regular))
                                    .foregroundStyle(style.theme == t ? style.p.ink : style.p.muted)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.press)
                        .accessibilityLabel(t.label + " background")
                        .accessibilityAddTraits(style.theme == t ? .isSelected : [])
                    }
                }
            }
            .padding(.vertical, 12)
            .overlay(alignment: .top) { Rectangle().fill(style.p.line).frame(height: 1) }
            row("Font") {
                Segmented(options: ReadingFont.allCases.map { ($0, $0.label) }, selection: style.font, compact: true) { style.font = $0; Haptics.tap() }
            }
            row("Weight") {
                Segmented(options: [(false, "Regular"), (true, "Bold")], selection: style.bold, compact: true) { style.bold = $0; Haptics.tap() }
            }
            row("Spacing") {
                Segmented(options: LineSpacing.allCases.map { ($0, $0.label) }, selection: style.spacing, compact: true) { style.spacing = $0; Haptics.tap() }
            }
        }
    }

    private func row<Content: View>(_ label: String, rule: Bool = true, @ViewBuilder _ content: () -> Content) -> some View {
        HStack {
            Text(label).font(.body).foregroundStyle(style.p.muted)
            Spacer()
            content()
        }
        .frame(minHeight: 56)
        .overlay(alignment: .top) { if rule { Rectangle().fill(style.p.line).frame(height: 1) } }
    }

    private func stepButton(_ label: String, fontSize: CGFloat, enabled: Bool, _ action: @escaping () -> Void) -> some View {
        Button { action(); Haptics.tap() } label: {
            Text("A").font(.system(size: fontSize, weight: .semibold)).foregroundStyle(style.p.ink)
                .frame(width: 44, height: 36).contentShape(Capsule())
        }
        .buttonStyle(.press)
        .disabled(!enabled).opacity(enabled ? 1 : 0.3)
        .accessibilityLabel(label)
    }
}

struct SheetHeader: View {
    @Environment(Style.self) private var style
    @Environment(\.dismiss) private var dismiss
    let title: String

    var body: some View {
        HStack {
            Text(title).font(.title3.weight(.semibold)).foregroundStyle(style.p.ink).accessibilityAddTraits(.isHeader)
            Spacer()
            Button { dismiss() } label: { Icon(.close).foregroundStyle(style.p.ink).frame(width: 44, height: 44) }
                .buttonStyle(.press).accessibilityLabel("Close")
                .padding(.trailing, -10)
        }
        .frame(minHeight: 48)
        .padding(.top, 8)
    }
}

struct PrimaryButton: View {
    @Environment(Style.self) private var style
    let title: String
    var disabled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).font(.headline).foregroundStyle(style.p.onInk)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(style.p.ink, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.press)
        .disabled(disabled).opacity(disabled ? 0.4 : 1)
    }
}

/// The book's contents: every chapter it marks, with where you are. Tap one to go there.
struct ContentsSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(Style.self) private var style
    @Environment(\.dismiss) private var dismiss
    let book: Book

    private struct Entry: Identifiable { let id: Int; let title: String; let count: Int }

    var body: some View {
        let passages = model.passages(for: book.id)
        let entries = sections(passages)
        let here = entries.last { $0.id <= book.position }?.id
        VStack(spacing: 0) {
            SheetHeader(title: "Contents").padding(.horizontal, 16)
            if entries.count <= 1 {
                Text("This book doesn’t mark its chapters, so there’s nothing to list. Swipe to move through it, or start again from the top.")
                    .font(.subheadline).foregroundStyle(style.p.muted)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(.top, 8)
                Button { go(0) } label: { row(title: "Go to the start", detail: nil, current: false) }
                    .buttonStyle(.press(0.98)).padding(.top, 12)
                Spacer()
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(entries) { e in
                                Button { go(e.id) } label: {
                                    row(title: e.title, detail: "\(Int((Double(e.id) / Double(max(passages.count, 1)) * 100).rounded()))%",
                                        current: e.id == here, part: isPart(e.title))
                                }
                                .buttonStyle(.press(0.98))
                                .id(e.id)
                                .accessibilityLabel("\(e.title)\(e.id == here ? ", you are here" : "")")
                                .accessibilityAddTraits(e.id == here ? .isSelected : [])
                            }
                        }
                        .padding(.bottom, 24)
                    }
                    .onAppear { if let here { proxy.scrollTo(here, anchor: .center) } }
                }
            }
        }
        .padding(.top, 8)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(style.p.surface2)
    }

    /// Parts head a group of chapters, so they read as section titles.
    private func isPart(_ title: String) -> Bool { title.hasPrefix("Part ") || title.hasPrefix("Book ") }

    private func row(title: String, detail: String?, current: Bool, part: Bool = false) -> some View {
        HStack(spacing: 12) {
            Circle().fill(current ? style.p.ink : .clear).frame(width: 8, height: 8)
            Text(title)
                .font(part ? .footnote.weight(.semibold) : current ? .body.weight(.semibold) : .body)
                .textCase(part ? .uppercase : nil)
                .foregroundStyle(part && !current ? style.p.muted : style.p.ink)
                .multilineTextAlignment(.leading).lineLimit(2)
            Spacer(minLength: 8)
            if let detail { Text(detail).font(.subheadline).monospacedDigit().foregroundStyle(style.p.muted) }
        }
        .padding(.horizontal, 16).padding(.top, part ? 12 : 0).frame(minHeight: part ? 44 : 52)
        .background(current ? style.p.surface3 : .clear)
        .contentShape(Rectangle())
    }

    private func sections(_ passages: [Passage]) -> [Entry] {
        var out: [Entry] = []
        for (i, p) in passages.enumerated() where out.last?.title != p.chapter {
            out.append(Entry(id: i, title: p.chapter.isEmpty ? "Beginning" : p.chapter, count: 0))
        }
        return out
    }

    private func go(_ index: Int) {
        book.position = index
        model.listener.follow(book.id, index)
        Haptics.tap()
        dismiss()
    }
}
