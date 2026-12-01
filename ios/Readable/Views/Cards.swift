import SwiftUI

extension Book.Status {
    var dot: Color {
        switch self {
        case .reading: .dotReading
        case .new: .dotNew
        case .finished: .dotFinished
        }
    }
}

extension Keepsake.Kind {
    var dot: Color {
        switch self {
        case .highlight: .dotHighlight
        case .note: .dotNote
        case .liked: .dotLiked
        case .saved: .dotBookmark
        case .word: .dotWord
        }
    }
}

/// A PDF's first page, or a plain card with the title.
struct Cover: View {
    @Environment(Style.self) private var style
    let book: Book
    var radius: CGFloat = 10

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: radius, style: .continuous).fill(style.p.surface2)
            if let data = book.cover, let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Text(book.title)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(style.p.ink)
                    .padding(radius < 8 ? 6 : 12)
                    .minimumScaleFactor(0.6)
            }
        }
        .aspectRatio(3 / 4, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(style.p.line))
        .accessibilityHidden(true)
    }
}

/// Cover, title and byline. Tap to read; hold for options.
struct BookTile: View {
    @Environment(AppModel.self) private var model
    @Environment(Style.self) private var style
    let book: Book
    @State private var confirmRemove = false

    var body: some View {
        let picked = model.selection.contains(book.id)
        Button { model.selecting ? model.toggleSelected(book) : model.open(book) } label: {
            VStack(alignment: .leading, spacing: 6) {
                Cover(book: book)
                    .overlay(alignment: .bottom) {
                        if book.status == .reading { ProgressLine(value: book.progress).padding(8) }
                    }
                    .overlay(alignment: .topTrailing) {
                        if model.selecting { SelectMark(on: picked).padding(6).transition(.scale.combined(with: .opacity)) }
                    }
                    .opacity(model.selecting && !picked ? 0.6 : 1)
                Text(book.title).font(.subheadline).foregroundStyle(style.p.ink).lineLimit(2).multilineTextAlignment(.leading)
                Text(book.progressLabel).font(.footnote).foregroundStyle(style.p.muted).lineLimit(1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(0.97))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(book.title), \(book.byline), \(book.status.label)\(book.status == .reading ? ", \(book.progress)% read" : "")")
        .accessibilityAddTraits(model.selecting && picked ? [.isButton, .isSelected] : .isButton)
        .contextMenu { if !model.selecting { BookMenu(book: book, confirmRemove: $confirmRemove) } }
        .removeBookDialog(book, isPresented: $confirmRemove)
    }
}

/// The tick shown on a book while choosing several.
struct SelectMark: View {
    @Environment(Style.self) private var style
    let on: Bool

    var body: some View {
        ZStack {
            Circle().fill(on ? style.p.ink : style.p.bg.opacity(0.7))
            Circle().strokeBorder(on ? .clear : style.p.ink.opacity(0.6), lineWidth: 1.5)
            if on { Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(style.p.onInk) }
        }
        .frame(width: 24, height: 24)
        .accessibilityHidden(true)
    }
}

/// A thin bar showing how far into a book you are.
struct ProgressLine: View {
    @Environment(Style.self) private var style
    let value: Int

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(style.p.line2)
                Capsule().fill(style.p.ink).frame(width: max(4, g.size.width * CGFloat(value) / 100))
            }
        }
        .frame(height: 4)
        .accessibilityHidden(true)
    }
}

extension Book {
    var progressLabel: String {
        switch status {
        case .new: "Not started"
        case .finished: "Finished"
        case .reading: "\(progress)% read"
        }
    }
}

struct BookMenu: View {
    @Environment(AppModel.self) private var model
    let book: Book
    @Binding var confirmRemove: Bool

    var body: some View {
        Button { model.open(book) } label: { Label("Read", systemImage: "book") }
        Button { model.open(book, at: 0) } label: { Label("Start from the beginning", systemImage: "arrow.counterclockwise") }
        Button {
            withAnimation(.snappy(duration: 0.25)) { model.selecting = true; model.selection = [book.id] }
        } label: { Label("Select books", systemImage: "checkmark.circle") }
        Divider()
        Button(role: .destructive) { confirmRemove = true } label: { RemoveLabel("Remove from library") }
    }
}

extension View {
    func removeBookDialog(_ book: Book, isPresented: Binding<Bool>) -> some View {
        modifier(RemoveBookDialog(book: book, isPresented: isPresented))
    }
}

private struct RemoveBookDialog: ViewModifier {
    @Environment(AppModel.self) private var model
    let book: Book
    @Binding var isPresented: Bool

    func body(content: Content) -> some View {
        content.confirmationDialog("Remove “\(book.title)”?", isPresented: $isPresented, titleVisibility: .visible) {
            Button("Remove book", role: .destructive) { model.remove(book) }
        } message: { Text("Anything you saved from it stays in Saved.") }
    }
}

/// A saved item: a highlight, note, like or bookmark. Long text is cut short.
struct KeepsakeCard: View {
    @Environment(AppModel.self) private var model
    @Environment(Style.self) private var style
    let item: Keepsake
    var you = false
    var lines = 6
    /// On Home's activity feed: relative time instead of a date.
    var feed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(you ? item.kind.you : item.kind.one)
                .font(.headline).foregroundStyle(style.p.ink)
            switch item.kind {
            case .highlight:
                quote(item.quote, color: style.p.ink, lines: lines, bar: Color(hex: item.color.hex))
            case .note:
                Text(item.note).font(.body).foregroundStyle(style.p.ink).lineLimit(lines - 2)
                if !item.quote.isEmpty { quote(item.quote, color: style.p.muted, lines: 2).font(.subheadline) }
            case .liked, .saved:
                Text(item.passage).font(.body).foregroundStyle(style.p.ink).lineLimit(lines)
            case .word:
                Text(item.quote).font(.system(.title3, design: .serif).weight(.semibold)).foregroundStyle(style.p.ink)
                Text(item.note).font(.subheadline).foregroundStyle(style.p.muted).lineLimit(lines - 2)
            }
            HStack(alignment: .center) {
                Text(feed ? item.feedMeta : item.meta).font(.footnote).foregroundStyle(style.p.muted).lineLimit(2)
                Spacer(minLength: 4)
                Menu {
                    Button { model.open(item) } label: { Label("Open passage", systemImage: "book") }
                    if item.kind == .note {
                        Button { model.noteDraft = NoteDraft(bookID: item.bookID, index: item.index, quote: item.quote, editing: item) } label: {
                            Label("Edit note", systemImage: "pencil")
                        }
                    }
                    if item.kind != .word {
                        Button { model.shareItem = item } label: { Label("Share…", systemImage: "square.and.arrow.up") }
                    }
                    Button { UIPasteboard.general.string = item.kind == .note ? "\(item.note)\n\n“\(item.quote)”" : item.excerpt; model.say("Copied") } label: {
                        Label("Copy", systemImage: "doc.on.doc")
                    }
                    Divider()
                    Button(role: .destructive) { model.remove(item) } label: { RemoveLabel("Remove") }
                } label: {
                    Icon(.more, .md).foregroundStyle(style.p.muted).frame(width: 44, height: 32).contentShape(Rectangle())
                }
                .accessibilityLabel("More options")
                .padding(.trailing, -12)
            }
        }
        .multilineTextAlignment(.leading)
        .lineSpacing(3)
        .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(style.p.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(style.p.line))
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .onTapGesture { model.open(item) }
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the passage")
    }

    private func quote(_ text: String, color: Color, lines: Int, bar: Color? = nil) -> some View {
        HStack(spacing: 12) {
            Rectangle().fill(bar ?? style.p.tint).frame(width: bar == nil ? 2 : 3)
            Text(text).foregroundStyle(color).lineLimit(lines)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
