import SwiftData
import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(Style.self) private var style
    @Query private var books: [Book]
    @Query(sort: \Keepsake.createdAt, order: .reverse) private var kept: [Keepsake]

    /// How many of each Home shows before you have to open the full page.
    private static let bookCount = 3
    private static let feedCount = 6

    var body: some View {
        if books.isEmpty { empty } else { active }
    }

    /// The three books on Home. Anything you've started comes first, most recently read
    /// first; if you haven't started anything yet, it's simply the three you added last.
    private var recent: [Book] {
        let started = books.filter { $0.openedAt != nil }.sorted { $0.lastTouched > $1.lastTouched }
        let untouched = books.filter { $0.openedAt == nil }.sorted { $0.addedAt > $1.addedAt }
        return Array((started + untouched).prefix(Self.bookCount))
    }

    private var active: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                TodayCard()
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeader(title: "Recents", link: "Open library") { model.go(.library) }
                    // Three across, fixed — the whole shelf is visible without scrolling, and a
                    // single book keeps its third of the width instead of stretching.
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top),
                                             count: Self.bookCount), spacing: 20) {
                        ForEach(recent) { BookTile(book: $0) }
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeader(title: "Your activity", link: "Open saved") { model.go(.saved) }
                    if kept.isEmpty {
                        Text("Like, bookmark, highlight or note a passage and it will show up here.")
                            .font(.subheadline).foregroundStyle(style.p.muted)
                            .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                            .background(style.p.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(style.p.line))
                    } else {
                        VStack(spacing: 12) {
                            ForEach(kept.prefix(Self.feedCount)) { KeepsakeCard(item: $0, you: true, lines: 4, feed: true) }
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 120)
        }
        .scrollIndicators(.hidden)
    }

    private var empty: some View {
        VStack(spacing: 40) {
            Spacer()
            Text("Your library is empty").font(.body).foregroundStyle(style.p.muted)
            ShelfArt()
            HStack(spacing: 0) {
                Button { model.showImporter = true } label: {
                    Text("Add a book").font(.system(size: 15, weight: .semibold)).foregroundStyle(style.p.onInk)
                        .padding(.horizontal, 18).frame(minHeight: 44).background(style.p.ink, in: Capsule())
                }
                Button { model.showPaste = true } label: {
                    Text("Paste text").font(.system(size: 15, weight: .semibold)).foregroundStyle(style.p.muted)
                        .padding(.horizontal, 18).frame(minHeight: 44)
                }
                Button { model.addFreeBooks(); Haptics.tap() } label: {
                    Text("Free books").font(.system(size: 15, weight: .semibold)).foregroundStyle(style.p.muted)
                        .padding(.horizontal, 18).frame(minHeight: 44)
                }
            }
            .buttonStyle(.press)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(4)
            .frame(maxWidth: 360)
            .background(style.p.surface3, in: Capsule())
            .overlay(Capsule().strokeBorder(style.p.line2))
            Spacer()
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 16)
    }
}

/// The illustrated shelf on the empty home screen.
private struct ShelfArt: View {
    @Environment(Style.self) private var style
    private let books: [(Color, Color, CGFloat, CGFloat, String)] = [
        (Color(hex: 0x6F6F2C), .dotFinished, 42, 170, "DONE"),
        (Color(hex: 0xE3CDB5), .dotNew, 56, 194, "NEW"),
        (Color(hex: 0x3F4A7A), .dotNew, 54, 186, "NEW"),
        (Color(hex: 0x6B3E5E), .dotNew, 50, 180, "NEW"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(books.indices, id: \.self) { i in
                    let (fill, cap, w, h, label) = books[i]
                    ZStack(alignment: .top) {
                        UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 1, bottomTrailingRadius: 1, topTrailingRadius: 3).fill(fill)
                        Rectangle().fill(cap).frame(height: 5)
                        VStack(spacing: 10) {
                            Spacer()
                            Rectangle().fill(.white.opacity(0.3)).frame(height: 1).padding(.horizontal, 6)
                            Text(label).font(.system(size: 8, weight: .semibold)).tracking(0.8).foregroundStyle(.white.opacity(0.75))
                        }
                        .padding(.bottom, 12)
                    }
                    .frame(width: w, height: h)
                    .clipShape(UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 1, bottomTrailingRadius: 1, topTrailingRadius: 3))
                }
            }
            RoundedRectangle(cornerRadius: 3).fill(style.p.surface3).frame(width: 300, height: 6)
                .shadow(color: .black.opacity(0.35), radius: 7, y: 8)
        }
        .accessibilityHidden(true)
    }
}
