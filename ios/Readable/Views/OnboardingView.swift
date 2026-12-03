import SwiftUI

/// Four screens on first launch, from the "Onboarding" section in Figma: what Readable is,
/// reading with highlights, the saved collection, and a daily goal. Shown again after
/// "Erase all data".
struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @Environment(Style.self) private var style
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = 0

    private struct Page {
        let image: String
        let lead: String
        let title: String
        let body: String
        let alt: String
    }

    private let pages: [Page] = [
        Page(image: "onboarding-1", lead: "Rediscover the", title: "joy of the reading",
             body: "Discover a better way to enjoy your books, one passage at a time.",
             alt: "Readable's Home screen with your recent books"),
        Page(image: "onboarding-2", lead: "A more interactive", title: "way to read",
             body: "Press and hold any words to highlight them, look it up, add a note, or share them.",
             alt: "A passage with words selected and the Highlight, Note, Explain and Copy menu"),
        Page(image: "onboarding-3", lead: "Keep a collection", title: "of the good stuff",
             body: "Revisit your favorite passages, highlights and thoughts whenever you want.",
             alt: "The Saved screen with highlights, notes and words"),
        Page(image: "onboarding-4", lead: "What’s your", title: "reading rhythm?",
             body: "Build a reading habit at a pace that feels right for you. What’s a comfortable daily goal?",
             alt: "Your reading, with today's goal ring and streaks"),
    ]

    private static let dotBlue = Color(hex: 0x315CD6)

    private var isLast: Bool { page == pages.count - 1 }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button("Skip") { finish() }
                    .font(.body.weight(.medium)).foregroundStyle(style.p.muted)
                    .frame(minWidth: 44, minHeight: 44)
                    .opacity(isLast ? 0 : 1)
                    .disabled(isLast)
                    .accessibilityHidden(isLast)
            }
            .frame(height: 44)
            .padding(.horizontal, 16)

            TabView(selection: $page) {
                ForEach(pages.indices, id: \.self) { i in
                    pageView(i).tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: page)

            HStack(spacing: 9) {
                ForEach(pages.indices, id: \.self) { i in
                    Capsule().fill(i == page ? Self.dotBlue : style.p.line2)
                        .frame(width: i == page ? 22 : 9, height: 7)
                }
            }
            .animation(.snappy(duration: 0.25), value: page)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Page \(page + 1) of \(pages.count)")
            .padding(.bottom, 20)

            Button {
                if !isLast { page += 1; Haptics.tap() } else { finish() }
            } label: {
                Text(isLast ? "Start reading" : "Continue")
                    .font(.headline).foregroundStyle(style.p.onInk)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(style.p.ink, in: RoundedRectangle(cornerRadius: 17, style: .continuous))
                    .contentTransition(.opacity)
            }
            .buttonStyle(.press)
            .padding(.horizontal, 25).padding(.bottom, 12)
        }
        .background(style.p.bg.ignoresSafeArea())
    }

    private func pageView(_ i: Int) -> some View {
        let p = pages[i]
        return VStack(alignment: .leading, spacing: 0) {
            Image(p.image)
                .resizable()
                .aspectRatio(1038.0 / 1146.0, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
                .frame(maxWidth: .infinity)
                .frame(maxHeight: 400)
                .accessibilityLabel(p.alt)
            Spacer(minLength: 20).frame(maxHeight: 50)
            headline(p, showsMark: i == 0)
            Text(p.body)
                .font(.system(size: 16)).foregroundStyle(style.p.muted)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
            if i == pages.count - 1 { goalPicker.padding(.top, 18) }
            Spacer(minLength: 12)
        }
        .padding(.horizontal, 28)
    }

    /// Screen one puts the mark between “Rediscover” and “the”. Later screens stay a two-line headline.
    @ViewBuilder
    private func headline(_ p: Page, showsMark: Bool) -> some View {
        if showsMark {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: 0) {
                    Text("Rediscover")
                    headlineMark
                        .padding(.leading, 14)
                        .padding(.trailing, 10)
                    Text("the")
                }
                .foregroundStyle(Color(hex: 0x949494))
                Text(p.title).foregroundStyle(style.p.ink)
            }
            .font(.custom("Onest-ExtraBold", size: 37))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(p.lead) \(p.title)")
            .accessibilityAddTraits(.isHeader)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                Text(p.lead).foregroundStyle(style.p.muted)
                Text(p.title).foregroundStyle(style.p.ink)
            }
            .font(.system(size: 34, weight: .heavy))
            .tracking(-0.6)
            .minimumScaleFactor(0.7)
            .lineLimit(1)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
        }
    }

    /// 40pt tile, 6pt corners, 30pt mark. On a light page the tile is black and the book is white,
    /// matching the Figma frame. On a dark page the tile flips so the square still shows.
    private var headlineMark: some View {
        let dark = style.theme.isDark
        let mark = Image("Logo").resizable()
        return Group {
            if dark { mark.colorInvert() } else { mark }
        }
        .frame(width: 30, height: 30)
        .frame(width: 40, height: 40)
        .background(dark ? Color.white : Color.black, in: RoundedRectangle(cornerRadius: 6, style: .circular))
        .accessibilityHidden(true)
    }

    private func finish() {
        Haptics.success()
        model.finishOnboarding()
    }

    /// 5, 10, 20 or 30 minutes; sets the daily goal straight away.
    private var goalPicker: some View {
        HStack(spacing: 6) {
            ForEach(ReadingLog.goals, id: \.self) { g in
                let on = model.log.goal == g
                Button {
                    withAnimation(.snappy(duration: 0.2)) { model.log.goal = g }
                    Haptics.tap()
                } label: {
                    Text("\(g) min")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(on ? style.p.onInk : style.p.ink)
                        .frame(maxWidth: .infinity, minHeight: 35)
                        .background(on ? style.p.ink : style.p.surface3, in: Capsule())
                }
                .buttonStyle(.press)
                .accessibilityLabel("\(g) minutes a day")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .frame(minHeight: 44)
    }
}
