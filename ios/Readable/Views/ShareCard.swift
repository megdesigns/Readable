import Photos
import SwiftUI

/// Backgrounds for a shared passage. Each carries its own ink, so the card reads the same
/// whatever theme the app is in.
enum ShareBackdrop: String, CaseIterable, Identifiable {
    case night, paper, gold, dusk, sage, rose
    // Pictures (asset "bg-<name>"), shown under a dark veil with white words. All are drawn
    // for Readable except Meadow (Unsplash, free to use).
    case dawn, haze, ridge, glow, moss, meadow, `static`, blossom, forest, dune, waves, twilight

    var id: String { rawValue }
    var label: String { rawValue.capitalized }

    /// The picture behind the words, if this is a photo background.
    var photo: String? {
        switch self {
        case .night, .paper, .gold, .dusk, .sage, .rose: nil
        default: "bg-" + rawValue
        }
    }

    var colors: [Color] {
        switch self {
        case .night: [Color(hex: 0x000000), Color(hex: 0x1C1C1C)]
        case .paper: [Color(hex: 0xFBF6E8), Color(hex: 0xEFE5C9)]
        case .gold: [Color(hex: 0xF0C35A), Color(hex: 0xC98A2B)]
        case .dusk: [Color(hex: 0x1B1F3A), Color(hex: 0x4B2E5E)]
        case .sage: [Color(hex: 0xE3EBDA), Color(hex: 0xA9BFA0)]
        case .rose: [Color(hex: 0xF8E4DF), Color(hex: 0xE3A69C)]
        default: [Color(hex: 0x000000), Color(hex: 0x1C1C1C)]
        }
    }

    var ink: Color {
        switch self {
        case .night: Color(hex: 0xFFFFFF)
        case .paper: Color(hex: 0x2B2416)
        case .gold: Color(hex: 0x1E1607)
        case .dusk: Color(hex: 0xF4EEF8)
        case .sage: Color(hex: 0x1F2A1C)
        case .rose: Color(hex: 0x3A1714)
        default: Color(hex: 0xFFFFFF)
        }
    }

    var accent: Color {
        switch self {
        case .night: Color(hex: 0xE7BE52)
        case .paper: Color(hex: 0x9A5B00)
        case .gold: Color(hex: 0x1E1607).opacity(0.55)
        case .dusk: Color(hex: 0xE7BE52)
        case .sage: Color(hex: 0x3D5235)
        case .rose: Color(hex: 0x7A2E26)
        default: Color(hex: 0xFFFFFF).opacity(0.9)
        }
    }

    var fill: LinearGradient { LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing) }
}

/// A backdrop's gradient, or its photo with a veil dark enough for white words on any picture.
struct BackdropFill: View {
    let backdrop: ShareBackdrop

    var body: some View {
        if let photo = backdrop.photo {
            Color.black
                .overlay { Image(photo).resizable().scaledToFill() }
                .overlay {
                    LinearGradient(colors: [.black.opacity(0.35), .black.opacity(0.5), .black.opacity(0.7)],
                                   startPoint: .top, endPoint: .bottom)
                }
                .clipped()
        } else {
            backdrop.fill
        }
    }
}

enum ShareShape: String, CaseIterable { case square, story }

extension Keepsake {
    /// The words a card leads with: the highlighted or noted words, else the whole passage.
    var shareQuote: String {
        let q = quote.trimmingCharacters(in: .whitespacesAndNewlines)
        if !q.isEmpty { return q }
        return kind == .note ? note : passage
    }

    /// Where it came from, as one line.
    var source: String { chapter.isEmpty ? bookTitle : "\(bookTitle) · \(chapter)" }

    func shareText(withNote: Bool) -> String {
        var out = "“\(shareQuote)”\n— \(source)"
        if withNote, kind == .note, !quote.isEmpty, !note.isEmpty { out += "\n\n\(note)" }
        return out
    }
}

/// The picture itself. Plain values only, so it renders the same on screen and to an image.
struct PassageCard: View {
    let quote: String
    let source: String
    let note: String?
    let backdrop: ShareBackdrop
    let shape: ShareShape
    let font: ReadingFont

    static let width: CGFloat = 360
    var height: CGFloat { shape == .square ? Self.width : Self.width * 16 / 9 }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("“")
                .font(.system(size: 64, weight: .bold, design: .serif))
                .foregroundStyle(backdrop.accent)
                .frame(height: 40, alignment: .top)
            Spacer(minLength: 8)
            Text(trimmed)
                .font(.system(size: size, weight: .semibold, design: font.design))
                .lineSpacing(size * 0.28)
                .foregroundStyle(backdrop.ink)
                .minimumScaleFactor(0.5)
            if let note, !note.isEmpty {
                HStack(spacing: 10) {
                    Rectangle().fill(backdrop.accent).frame(width: 2)
                    Text(note)
                        .font(.system(size: max(12, size * 0.6), design: font.design))
                        .foregroundStyle(backdrop.ink.opacity(0.8))
                        .lineLimit(shape == .square ? 3 : 6)
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 16)
            }
            Spacer(minLength: 12)
            HStack(alignment: .lastTextBaseline) {
                Text(source)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(backdrop.ink.opacity(0.7))
                    .lineLimit(2)
                Spacer(minLength: 12)
                Text("Readable")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(backdrop.accent)
            }
        }
        .multilineTextAlignment(.leading)
        .padding(28)
        .frame(width: Self.width, height: height, alignment: .topLeading)
        .background { BackdropFill(backdrop: backdrop) }
        .clipped()
    }

    /// Long passages are cut at a word so the card stays legible.
    private var trimmed: String {
        let limit = shape == .square ? 360 : 640
        guard quote.count > limit else { return quote }
        let cut = quote.prefix(limit)
        return (cut.lastIndex(of: " ").map { String(cut[..<$0]) } ?? String(cut)) + "…"
    }

    /// Shorter words get bigger type.
    private var size: CGFloat {
        let n = trimmed.count
        let base: CGFloat = n < 80 ? 28 : n < 160 ? 23 : n < 260 ? 19 : n < 400 ? 16 : 14
        return shape == .story ? base * 1.4 : base
    }
}

/// "Share": pick a background and shape, then send the card as an image or the words as text.
struct ShareSheet: View {
    @Environment(Style.self) private var style
    let item: Keepsake

    @AppStorage("shareBackdrop") private var backdrop: ShareBackdrop = .night
    @AppStorage("shareShape") private var shape: ShareShape = .square
    @AppStorage("shareFont") private var font: ReadingFont = .serif
    @State private var withNote = true
    @State private var image: UIImage?

    private var hasNote: Bool { item.kind == .note && !item.quote.isEmpty && !item.note.isEmpty }

    private var card: PassageCard {
        PassageCard(quote: item.shareQuote, source: item.source, note: hasNote && withNote ? item.note : nil,
                    backdrop: backdrop, shape: shape, font: font)
    }

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: "Share").padding(.horizontal, 16)
            ScrollView {
                VStack(spacing: 20) {
                    preview
                    controls
                }
                .padding(.horizontal, 16).padding(.bottom, 16)
            }
            .scrollIndicators(.hidden)
            actions.padding(.horizontal, 16).padding(.bottom, 8)
        }
        .padding(.top, 8)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(style.p.surface2)
        .task(id: "\(backdrop.rawValue)\(shape.rawValue)\(font.rawValue)\(withNote)") { render() }
    }

    private var preview: some View {
        let scale: CGFloat = shape == .square ? 0.86 : 0.62
        return card
            .scaleEffect(scale)
            .frame(width: PassageCard.width * scale, height: card.height * scale)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(style.p.line))
            .shadow(color: .black.opacity(style.theme.isDark ? 0 : 0.12), radius: 16, y: 6)
            .frame(maxWidth: .infinity)
            .padding(.top, 4)
            .animation(.snappy(duration: 0.28), value: shape)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Preview: \(item.shareQuote), from \(item.source)")
    }

    private var controls: some View {
        VStack(spacing: 0) {
            BackdropPicker(selection: $backdrop, font: font)
            .padding(.bottom, 12)
            row("Shape") {
                Segmented(options: [(ShareShape.square, "Square"), (.story, "Story")], selection: shape, compact: true) { shape = $0; Haptics.tap() }
            }
            row("Font") {
                Segmented(options: ReadingFont.allCases.map { ($0, $0.label) }, selection: font, compact: true) { font = $0; Haptics.tap() }
            }
            if hasNote {
                row("Include my note") {
                    Toggle("Include my note", isOn: $withNote).labelsHidden().tint(style.p.ink)
                }
            }
        }
    }

    private var actions: some View {
        VStack(spacing: 4) {
            if let image {
                HStack(spacing: 10) {
                    SaveImageButton(image: image)
                    ShareLink(item: Image(uiImage: image), preview: SharePreview(item.source, image: Image(uiImage: image))) {
                        Text("Share image").font(.headline).foregroundStyle(style.p.onInk)
                            .frame(maxWidth: .infinity, minHeight: 50)
                            .background(style.p.ink, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.press)
                }
            }
            ShareLink(item: item.shareText(withNote: withNote)) {
                Text("Share as text").font(.headline).foregroundStyle(style.p.ink)
                    .frame(maxWidth: .infinity, minHeight: 50).contentShape(Rectangle())
            }
            .buttonStyle(.press)
        }
    }

    private func row<Content: View>(_ label: String, @ViewBuilder _ content: () -> Content) -> some View {
        HStack {
            Text(label).font(.body).foregroundStyle(style.p.muted)
            Spacer()
            content()
        }
        .frame(minHeight: 56)
        .overlay(alignment: .top) { Rectangle().fill(style.p.line).frame(height: 1) }
    }

    @MainActor private func render() {
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3   // 1080 px wide
        image = renderer.uiImage
    }
}

/// Saves a card straight to Photos (asks once for permission to add, never to read).
struct SaveImageButton: View {
    @Environment(Style.self) private var style
    let image: UIImage
    @State private var state = Phase.ready
    enum Phase { case ready, saving, saved, denied }

    var body: some View {
        Button { save() } label: {
            HStack(spacing: 6) {
                Image(systemName: state == .saved ? "checkmark" : "square.and.arrow.down")
                    .font(.system(size: 15, weight: .semibold))
                Text(state == .saved ? "Saved" : state == .denied ? "No access" : "Save")
            }
            .font(.headline).foregroundStyle(style.p.ink)
            .padding(.horizontal, 18).frame(minHeight: 50)
            .background(style.p.surface3, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(style.p.line2))
            .contentTransition(.opacity)
        }
        .buttonStyle(.press)
        .disabled(state == .saving)
        .accessibilityLabel(state == .saved ? "Saved to Photos" : "Save to Photos")
        .onChange(of: image) { _, _ in state = .ready }
    }

    private func save() {
        state = .saving
        let image = image
        Task {
            let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
            guard status == .authorized || status == .limited else {
                state = .denied; Haptics.tap()
                return
            }
            do {
                try await PHPhotoLibrary.shared().performChanges {
                    PHAssetChangeRequest.creationRequestForAsset(from: image)
                }
                withAnimation(.snappy(duration: 0.2)) { state = .saved }
                Haptics.success()
            } catch {
                state = .ready
            }
        }
    }
}
