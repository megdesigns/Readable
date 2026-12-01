import SwiftUI

/// Four screens on first launch: what Readable is, keeping passages, listening and
/// explaining, and a daily goal. Shown again after "Erase all data".
struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @Environment(Style.self) private var style
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = 0

    private let pages: [(title: String, body: String)] = [
        ("Books, one passage at a time", "Add a PDF or text file and read it in short, calm passages. Three classics are already on your shelf."),
        ("Keep what matters", "Press and hold any words to highlight them, add a note, or share them as a card."),
        ("Listen, or ask what it means", "Readable can read to you, even with your screen locked. Select a word to have it explained, then save it to Words."),
        ("A little every day", "Pick a daily goal. Any day you read keeps your streak going."),
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                if page < pages.count - 1 {
                    Button("Skip") { finish() }
                        .font(.body.weight(.medium)).foregroundStyle(style.p.muted)
                        .frame(minWidth: 44, minHeight: 44)
                }
            }
            .frame(height: 44)
            .padding(.horizontal, 16)

            TabView(selection: $page) {
                ForEach(pages.indices, id: \.self) { i in
                    VStack(spacing: 0) {
                        Spacer(minLength: 8)
                        art(i).frame(height: 300).frame(maxWidth: .infinity)
                        Spacer(minLength: 24)
                        VStack(spacing: 12) {
                            Text(pages[i].title).font(.title.weight(.bold)).foregroundStyle(style.p.ink)
                                .accessibilityAddTraits(.isHeader)
                            Text(pages[i].body).font(.body).foregroundStyle(style.p.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                        if i == pages.count - 1 { goalPicker.padding(.top, 24) }
                        Spacer(minLength: 16)
                    }
                    .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: page)

            HStack(spacing: 8) {
                ForEach(pages.indices, id: \.self) { i in
                    Capsule().fill(i == page ? style.p.ink : style.p.line2)
                        .frame(width: i == page ? 20 : 8, height: 8)
                }
            }
            .animation(.snappy(duration: 0.25), value: page)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Page \(page + 1) of \(pages.count)")
            .padding(.bottom, 20)

            Button {
                if page < pages.count - 1 { page += 1; Haptics.tap() } else { finish() }
            } label: {
                Text(page < pages.count - 1 ? "Continue" : "Start reading")
                    .font(.headline).foregroundStyle(style.p.onInk)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(style.p.ink, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .contentTransition(.opacity)
            }
            .buttonStyle(.press)
            .padding(.horizontal, 16).padding(.bottom, 12)
        }
        .background(style.p.bg.ignoresSafeArea())
    }

    private func finish() {
        Haptics.success()
        model.finishOnboarding()
    }

    // MARK: Pictures

    @ViewBuilder private func art(_ i: Int) -> some View {
        switch i {
        case 0: covers
        case 1: keepArt
        case 2: explainArt
        default: goalArt
        }
    }

    /// The three starter covers, fanned out.
    private var covers: some View {
        ZStack {
            ForEach(Array(Starters.all.enumerated()), id: \.offset) { n, info in
                StarterCover(info: info)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .scaleEffect(1.12)
                    .shadow(color: .black.opacity(0.3), radius: 14, y: 8)
                    .rotationEffect(.degrees(Double(n - 1) * 9))
                    .offset(x: CGFloat(n - 1) * 104, y: n == 1 ? -12 : 10)
                    .zIndex(n == 1 ? 1 : 0)
            }
        }
        .accessibilityHidden(true)
    }

    /// A passage with words highlighted and the edit menu over them.
    private var keepArt: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                ForEach(["Highlight", "Note", "Explain", "Copy"], id: \.self) { item in
                    Text(item).font(.footnote.weight(.medium)).foregroundStyle(.white)
                        .padding(.horizontal, 11).padding(.vertical, 9)
                    if item != "Copy" { Rectangle().fill(.white.opacity(0.2)).frame(width: 1, height: 16) }
                }
            }
            .background(Color(hex: 0x2C2C2E), in: Capsule())
            .padding(.leading, 18).padding(.bottom, 10)
            Text(highlighted)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(style.p.ink)
                .lineSpacing(6)
                .padding(20)
                .background(style.p.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(style.p.line))
        }
        .padding(.horizontal, 28)
        .accessibilityHidden(true)
    }

    private var highlighted: AttributedString {
        var a = AttributedString("So we beat on, boats against the current, borne back ceaselessly into the past.")
        if let r = a.range(of: "boats against the current,") {
            a[r].backgroundColor = Color(hex: HighlightColor.yellow.hex).opacity(style.theme.isDark ? 0.42 : 0.5)
        }
        return a
    }

    /// A word, its meaning, and Saved to Words.
    private var explainArt: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "speaker.wave.2.fill").font(.footnote).foregroundStyle(style.p.mark)
                Text("Reading aloud · 1×").font(.footnote.weight(.medium)).foregroundStyle(style.p.muted)
            }
            HStack(spacing: 10) {
                Rectangle().fill(style.p.mark).frame(width: 2)
                Text("ceaselessly").font(.system(.title3, design: .serif)).foregroundStyle(style.p.ink)
            }
            .fixedSize(horizontal: false, vertical: true)
            Text("Without stopping; going on and on. Here, the boats keep being pushed back, no matter how hard they row.")
                .font(.subheadline).foregroundStyle(style.p.ink).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Image(systemName: "checkmark").font(.system(size: 13, weight: .semibold))
                Text("Saved to Words").font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(style.p.ink)
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(style.p.surface3, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(style.p.line2))
        }
        .padding(20)
        .background(style.p.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(style.p.line))
        .padding(.horizontal, 28)
        .accessibilityHidden(true)
    }

    /// The goal ring, filling as you pick.
    private var goalArt: some View {
        GoalRing(progress: 0.6, size: 180, line: 14) {
            VStack(spacing: 2) {
                Text("\(model.log.goal)").font(.system(size: 52, weight: .bold)).monospacedDigit()
                    .foregroundStyle(style.p.ink).contentTransition(.numericText())
                Text("minutes a day").font(.subheadline).foregroundStyle(style.p.muted)
            }
        }
        .animation(.snappy(duration: 0.3), value: model.log.goal)
        .accessibilityHidden(true)
    }

    private var goalPicker: some View {
        Segmented(options: ReadingLog.goals.map { ($0, "\($0) min") }, selection: model.log.goal) {
            model.log.goal = $0; Haptics.tap()
        }
        .padding(.horizontal, 28)
        .accessibilityLabel("Daily goal")
    }
}
