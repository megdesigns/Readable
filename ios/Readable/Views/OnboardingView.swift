import SwiftUI

/// Four welcome screens from the Onboarding section in Figma. Home is the first page;
/// these appear only when `showOnboarding` is turned on.
struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @Environment(Style.self) private var style
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = 0

    /// Dark frames use #171717, which is neither Night nor Charcoal. Light frames keep the theme.
    private enum Dark {
        static let page = Color(hex: 0x171717)
        static let lead = Color(hex: 0x949494)
        static let body = Color(hex: 0xE7E7E7)
        static let skip = Color(hex: 0x777777)
        static let dot = Color(hex: 0xC8C8C8)
        static let chip = Color(hex: 0xECECEC)
        static let ink = Color(hex: 0x171717)
    }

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

    private var onDarkPage: Bool { style.theme.isDark }
    private var isLast: Bool { page == pages.count - 1 }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button("Skip") { finish() }
                    .font(onDarkPage ? .system(size: 16, weight: .medium) : .body.weight(.medium))
                    .foregroundStyle(onDarkPage ? Dark.skip : style.p.muted)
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
                    Capsule().fill(i == page ? Self.dotBlue : (onDarkPage ? Dark.dot : style.p.line2))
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
                    .font(.headline)
                    .foregroundStyle(onDarkPage ? Dark.ink : style.p.onInk)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(onDarkPage ? Color.white : style.p.ink, in: RoundedRectangle(cornerRadius: 17, style: .continuous))
                    .contentTransition(.opacity)
            }
            .buttonStyle(.press)
            .padding(.horizontal, 25).padding(.bottom, 12)
        }
        .background((onDarkPage ? Dark.page : style.p.bg).ignoresSafeArea())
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
            headline(p, index: i)
            Text(p.body)
                .font(.system(size: 16))
                .foregroundStyle(onDarkPage ? Dark.body : style.p.muted)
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
    private func headline(_ p: Page, index: Int) -> some View {
        if index == 0 {
            pageOneHeadline(p)
        } else if onDarkPage {
            darkHeadline(p, index: index)
        } else {
            lightHeadline(p)
        }
    }

    private func pageOneHeadline(_ p: Page) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 0) {
                Text("Rediscover")
                headlineMark
                    .padding(.leading, 14)
                    .padding(.trailing, 10)
                Text("the")
            }
            .foregroundStyle(Dark.lead)
            Text(p.title).foregroundStyle(onDarkPage ? Color.white : style.p.ink)
        }
        .font(.custom("Onest-ExtraBold", size: 37))
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(p.lead) \(p.title)")
        .accessibilityAddTraits(.isHeader)
    }

    /// Dark screens 2–4 share Onest ExtraBold. Screen 3 keeps “of ” gray and “the good stuff” white.
    private func darkHeadline(_ p: Page, index: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(p.lead).foregroundStyle(Dark.lead)
            if index == 2 {
                HStack(spacing: 0) {
                    Text("of ").foregroundStyle(Dark.lead)
                    Text("the good stuff").foregroundStyle(.white)
                }
            } else {
                Text(p.title).foregroundStyle(.white)
            }
        }
        .font(.custom("Onest-ExtraBold", size: 37))
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(p.lead) \(p.title)")
        .accessibilityAddTraits(.isHeader)
    }

    private func lightHeadline(_ p: Page) -> some View {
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

    /// 40pt tile, 6pt corners, 30pt mark. On a light page the tile is black and the book is white.
    /// On a dark page the tile is white so it still reads on #171717.
    private var headlineMark: some View {
        let mark = Image("Logo").resizable()
        return Group {
            if onDarkPage { mark.colorInvert() } else { mark }
        }
        .frame(width: 30, height: 30)
        .frame(width: 40, height: 40)
        .background(onDarkPage ? Color.white : Color.black, in: RoundedRectangle(cornerRadius: 6, style: .circular))
        .accessibilityHidden(true)
    }

    private func finish() {
        Haptics.success()
        model.finishOnboarding()
    }

    /// 5, 10, 20 or 30 minutes; sets the daily goal straight away.
    /// On the dark page the chips stay light gray, and the chosen one is #171717.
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
                        .foregroundStyle(chipInk(selected: on))
                        .frame(maxWidth: .infinity, minHeight: 35)
                        .background(chipFill(selected: on), in: Capsule())
                }
                .buttonStyle(.press)
                .accessibilityLabel("\(g) minutes a day")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .frame(minHeight: 44)
    }

    private func chipFill(selected: Bool) -> Color {
        if onDarkPage { return selected ? Dark.ink : Dark.chip }
        return selected ? style.p.ink : style.p.surface3
    }

    private func chipInk(selected: Bool) -> Color {
        if onDarkPage { return selected ? Color.white : Dark.ink }
        return selected ? style.p.onInk : style.p.ink
    }
}
