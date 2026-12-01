import SwiftData
import SwiftUI

struct SavedView: View {
    @Environment(AppModel.self) private var model
    @Environment(Style.self) private var style
    @Query(sort: \Keepsake.createdAt, order: .reverse) private var kept: [Keepsake]
    @State private var filter: Keepsake.Kind?
    @State private var oldestFirst = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        Chip(title: "All", count: kept.count, selected: filter == nil) { filter = nil }
                        ForEach(Keepsake.Kind.allCases, id: \.self) { k in
                            Chip(title: k.label, count: kept.filter { $0.kind == k }.count, dot: k.dot, selected: filter == k) { filter = k }
                        }
                    }
                    .padding(.leading, 16)
                }
                SquareButton(icon: .sort, label: oldestFirst ? "Sort: oldest first" : "Sort: newest first") {
                    oldestFirst.toggle(); model.say(oldestFirst ? "Oldest first" : "Newest first")
                }
                .padding(.trailing, 16)
            }
            .padding(.top, 8)

            ScrollView {
                if shown.isEmpty {
                    VStack(spacing: 6) {
                        Text(kept.isEmpty ? "Nothing saved yet" : "No matches").font(.headline).foregroundStyle(style.p.ink)
                        Text(kept.isEmpty
                             ? "While reading, tap Like or Bookmark, or press and hold words to highlight them, add a note, or explain and save a word."
                             : "Try another search or filter.")
                            .font(.subheadline).foregroundStyle(style.p.muted)
                    }
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity).padding(.horizontal, 24).padding(.vertical, 48)
                } else {
                    Masonry(items: shown)
                        .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 120)
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    private var shown: [Keepsake] {
        let q = model.query.trimmingCharacters(in: .whitespaces).lowercased()
        let list = kept.filter { k in
            (filter == nil || k.kind == filter)
                && (q.isEmpty || [k.bookTitle, k.chapter, k.passage, k.quote, k.note].contains { $0.lowercased().contains(q) })
        }
        return oldestFirst ? list.reversed() : list
    }
}

/// Two columns, each card placed in whichever column is shorter so far.
private struct Masonry: View {
    let items: [Keepsake]

    var body: some View {
        let columns = split()
        HStack(alignment: .top, spacing: 12) {
            ForEach(0..<2, id: \.self) { c in
                LazyVStack(spacing: 12) {
                    ForEach(columns[c]) { KeepsakeCard(item: $0, lines: 7) }
                }
            }
        }
    }

    private func split() -> [[Keepsake]] {
        var cols: [[Keepsake]] = [[], []]
        var heights: [Double] = [0, 0]
        for item in items {
            // Rough height: title and footer, plus the (truncated) text.
            let chars = Double(min(item.excerpt.count, 7 * 22)) + (item.kind == .note && !item.quote.isEmpty ? 44 : 0)
            let h = 90 + chars / 22 * 24
            let c = heights[0] <= heights[1] ? 0 : 1
            cols[c].append(item); heights[c] += h + 12
        }
        return cols
    }
}
