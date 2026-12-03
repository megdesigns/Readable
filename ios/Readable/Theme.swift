import Observation
import SwiftUI
import UIKit

// MARK: - Backgrounds

/// Two dark, two light to start. Add a case (and its palette) to grow the set.
enum ReadingTheme: String, CaseIterable, Identifiable {
    case night, charcoal, paper, cloud

    var id: String { rawValue }
    var label: String { rawValue.capitalized }
    var isDark: Bool { self == .night || self == .charcoal }

    var palette: Palette {
        switch self {
        case .night:
            Palette(bg: 0x000000, surface: 0x0C0C0C, surface2: 0x111111, surface3: 0x1C1C1C, line: 0x242424, line2: 0x2C2C2C,
                    ink: 0xFFFFFF, muted: 0x8C8C8C, tint: 0xC8C8C2, mark: 0xE7BE52)
        case .charcoal:
            Palette(bg: 0x1F1F1F, surface: 0x262626, surface2: 0x2A2A2A, surface3: 0x333333, line: 0x3A3A3A, line2: 0x444444,
                    ink: 0xF2F2F0, muted: 0xA3A3A0, tint: 0xD0D0CC, mark: 0xF0C35A)
        case .paper:
            Palette(bg: 0xF7F0DC, surface: 0xFBF6E8, surface2: 0xFFFAF0, surface3: 0xEFE5C9, line: 0xE2D6B5, line2: 0xD8CAA4,
                    ink: 0x2B2416, muted: 0x6B5F45, tint: 0x4A3F29, mark: 0x9A5B00)
        case .cloud:
            Palette(bg: 0xF4F4F1, surface: 0xFAFAF8, surface2: 0xFFFFFF, surface3: 0xE9E9E5, line: 0xDEDED9, line2: 0xD3D3CD,
                    ink: 0x1A1A1A, muted: 0x63635F, tint: 0x3A3A3A, mark: 0x9A6B00)
        }
    }
}

struct Palette {
    let bg, surface, surface2, surface3, line, line2, ink, muted, tint, mark: Color
    var onInk: Color { bg }

    init(bg: UInt32, surface: UInt32, surface2: UInt32, surface3: UInt32, line: UInt32, line2: UInt32,
         ink: UInt32, muted: UInt32, tint: UInt32, mark: UInt32) {
        self.bg = Color(hex: bg); self.surface = Color(hex: surface); self.surface2 = Color(hex: surface2)
        self.surface3 = Color(hex: surface3); self.line = Color(hex: line); self.line2 = Color(hex: line2)
        self.ink = Color(hex: ink); self.muted = Color(hex: muted); self.tint = Color(hex: tint); self.mark = Color(hex: mark)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    static let dotReading = Color(hex: 0xE7BE52)
    static let dotNew = Color(hex: 0x8F8F8F)
    static let dotFinished = Color(hex: 0x4CC36B)
    static let dotHighlight = Color(hex: 0xE7BE52)
    static let dotNote = Color(hex: 0x8F8F8F)
    static let dotLiked = Color(hex: 0xE5484D)
    static let dotBookmark = Color(hex: 0x6E9BF5)
    static let dotWord = Color(hex: 0xA58BF5)
}

// MARK: - Reading style (persisted)

enum ReadingFont: String, CaseIterable, Identifiable {
    case sans, serif
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
    var design: Font.Design { self == .serif ? .serif : .default }
}

enum LineSpacing: String, CaseIterable, Identifiable {
    case tight, normal, loose
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
    var multiple: CGFloat { switch self { case .tight: 1.3; case .normal: 1.42; case .loose: 1.65 } }
}

@Observable
final class Style {
    /// True until the reader picks a background or taps the sun / moon button.
    var followsSystem: Bool { didSet { save(Self.followsKey, followsSystem) } }
    var theme: ReadingTheme {
        didSet {
            guard !followsSystem else { return }
            save("theme", theme.rawValue)
            save(theme.isDark ? "lastDark" : "lastLight", theme.rawValue)
        }
    }
    var size: Double { didSet { save("textSize", size) } }
    var font: ReadingFont { didSet { save("font", font.rawValue) } }
    var bold: Bool { didSet { save("bold", bold) } }
    var spacing: LineSpacing { didSet { save("spacing", spacing.rawValue) } }

    static let sizes: ClosedRange<Double> = 18...36
    private static let followsKey = "themeFollowsSystem"

    init() {
        let d = UserDefaults.standard
        // A saved theme means they already chose one, before this setting existed.
        // Keep the choice in a local: reading followsSystem here would touch self
        // before the other stored properties are set, and didSet must not run.
        let follow = (d.object(forKey: Self.followsKey) as? Bool) ?? (d.string(forKey: "theme") == nil)
        theme = follow
            ? Self.theme(for: UIScreen.main.traitCollection.userInterfaceStyle)
            : (ReadingTheme(rawValue: d.string(forKey: "theme") ?? "") ?? .night)
        followsSystem = follow
        size = d.object(forKey: "textSize") as? Double ?? 24
        font = ReadingFont(rawValue: d.string(forKey: "font") ?? "") ?? .sans
        bold = d.object(forKey: "bold") as? Bool ?? true
        spacing = LineSpacing(rawValue: d.string(forKey: "spacing") ?? "") ?? .normal
    }

    var p: Palette { theme.palette }

    /// Night when the phone is in Dark Mode, paper when it is in Light Mode.
    static func theme(for style: UIUserInterfaceStyle) -> ReadingTheme {
        style == .light ? .paper : .night
    }

    /// Keep the background matched to the phone, until the reader chooses one.
    func applySystem(_ scheme: ColorScheme) {
        guard followsSystem else { return }
        let next: ReadingTheme = scheme == .dark ? .night : .paper
        if theme != next { theme = next }
    }

    /// A background picked in Reading style, or with the sun / moon button.
    func choose(_ next: ReadingTheme) {
        followsSystem = false
        theme = next
        save("theme", next.rawValue)
        save(next.isDark ? "lastDark" : "lastLight", next.rawValue)
    }

    /// The sun / moon button: swap to the last-used background on the other side.
    func flipLightDark() {
        let d = UserDefaults.standard
        let next = theme.isDark
            ? ReadingTheme(rawValue: d.string(forKey: "lastLight") ?? "") ?? .paper
            : ReadingTheme(rawValue: d.string(forKey: "lastDark") ?? "") ?? .night
        choose(next)
    }

    private func save(_ key: String, _ value: Any) { UserDefaults.standard.set(value, forKey: key) }
}

// MARK: - Icons (your Figma icon set, as template vectors)

enum Ic: String {
    case arrow, bookmark, bookmarkFill = "bookmark-fill", caret, clip, close, delete, grid, heart, heartFill = "heart-fill"
    case home, library, list, moon, more, note, pause, pencil, playSolid = "play-solid", play, plus, restart, search, sort, sun, tt, upload
}

/// Standard icon sizes: 24 for controls, 20 inline, 16 inside small buttons.
enum IconSize: CGFloat { case lg = 24, md = 20, sm = 16, xs = 14 }

struct Icon: View {
    let name: Ic
    var size: IconSize = .lg
    init(_ name: Ic, _ size: IconSize = .lg) { self.name = name; self.size = size }

    var body: some View {
        Image("ic-" + name.rawValue)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size.rawValue, height: size.rawValue)
            .accessibilityHidden(true)
    }
}

// MARK: - Shared components

/// The round 36pt icon button in the top bar, with a 44pt tap target.
struct CircleIconButton: View {
    @Environment(Style.self) private var style
    let icon: Ic
    let label: String
    var active = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Icon(icon)
                .foregroundStyle(active ? style.p.onInk : style.p.ink)
                .frame(width: 36, height: 36)
                .background(active ? style.p.ink : style.p.surface3, in: Circle())
                .overlay(Circle().strokeBorder(active ? .clear : style.p.line2))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.press)
        .accessibilityLabel(label)
    }
}

/// Filter chip with an optional status dot and a count.
struct Chip: View {
    @Environment(Style.self) private var style
    let title: String
    let count: Int
    var dot: Color?
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button { withAnimation(.snappy(duration: 0.25)) { action() } } label: {
            HStack(spacing: 6) {
                if let dot { Circle().fill(dot).frame(width: 8, height: 8) }
                Text(title).fontWeight(.semibold)
                Text("\(count)").foregroundStyle(selected ? style.p.onInk.opacity(0.7) : style.p.muted)
            }
            .font(.footnote)
            .foregroundStyle(selected ? style.p.onInk : style.p.ink)
            .padding(.horizontal, 14)
            .frame(minHeight: 36)
            .background(selected ? style.p.ink : style.p.surface2, in: Capsule())
            .overlay(Capsule().strokeBorder(selected ? .clear : style.p.line))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press)
        .accessibilityLabel("\(title), \(count)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Square 44pt tool button (sort, grid / list).
struct SquareButton: View {
    @Environment(Style.self) private var style
    let icon: Ic
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Icon(icon)
                .foregroundStyle(style.p.ink)
                .frame(width: 44, height: 44)
                .background(style.p.surface2, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(style.p.line))
        }
        .buttonStyle(.press)
        .accessibilityLabel(label)
    }
}

/// Two or three options in a pill (Read | Saved, Sans | Serif …).
struct Segmented<T: Hashable>: View {
    @Environment(Style.self) private var style
    @Namespace private var pill
    let options: [(T, String)]
    let selection: T?
    var compact = false
    let pick: (T) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.0) { value, label in
                let on = value == selection
                Button { withAnimation(.snappy(duration: 0.28)) { pick(value) } } label: {
                    Text(label)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(on ? style.p.onInk : style.p.muted)
                        .padding(.horizontal, compact ? 14 : 16)
                        .frame(minWidth: compact ? 0 : 72, minHeight: 36)
                        .background { if on { Capsule().fill(style.p.ink).matchedGeometryEffect(id: "pill", in: pill) } }
                        .contentShape(Capsule())
                }
                .buttonStyle(.press)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(4)
        .background(style.p.surface3, in: Capsule())
        .overlay(Capsule().strokeBorder(style.p.line2))
    }
}

/// Progressive blur behind floating bottom controls.
struct EdgeBlur: View {
    @Environment(Style.self) private var style
    var height: CGFloat = 150

    var body: some View {
        Rectangle()
            .fill(.ultraThinMaterial)
            .environment(\.colorScheme, style.theme.isDark ? .dark : .light)
            .overlay(style.p.bg.opacity(0.35))
            .mask(LinearGradient(colors: [.clear, .black.opacity(0.85), .black], startPoint: .top, endPoint: .bottom))
            .frame(height: height)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

struct SectionHeader: View {
    @Environment(Style.self) private var style
    let title: String
    var link: String?
    var action: (() -> Void)?

    var body: some View {
        HStack {
            Text(title).font(.title3.weight(.semibold)).foregroundStyle(style.p.ink).accessibilityAddTraits(.isHeader)
            Spacer()
            if let link, let action {
                Button(action: action) {
                    HStack(spacing: 4) { Text(link).font(.body.weight(.medium)); Icon(.arrow, .xs) }
                        .foregroundStyle(style.p.muted)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.press)
            }
        }
    }
}

/// Buttons give a little under the finger. With Reduce Motion on, they only dim.
struct PressStyle: ButtonStyle {
    var scale: CGFloat = 0.94
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? scale : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressStyle {
    static var press: PressStyle { PressStyle() }
    static func press(_ scale: CGFloat) -> PressStyle { PressStyle(scale: scale) }
}

/// A red trash icon for menus. iOS colours a destructive item's text red but leaves its
/// icon in the app tint, so the image carries its own colour.
struct RemoveLabel: View {
    let title: String
    init(_ title: String) { self.title = title }

    var body: some View {
        Label {
            Text(title)
        } icon: {
            Image(uiImage: UIImage(systemName: "trash")!.withTintColor(.systemRed, renderingMode: .alwaysOriginal))
        }
    }
}
