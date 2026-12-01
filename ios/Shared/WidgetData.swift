import Foundation

/// What the app hands the home-screen widgets: your highlights and notes for the daily
/// passage, and today's reading for the streak. Shared through the app group.
struct WidgetData: Codable {
    struct Item: Codable, Hashable {
        let id: String
        let quote: String
        let source: String
    }

    var items: [Item] = []
    var streak = 0
    var todayMinutes = 0
    var goal = 10
    var readToday = false
    /// The day the minutes belong to ("2026-12-01").
    var day = ""

    static func key(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Minutes read on that day; after midnight, yesterday's no longer count.
    func minutes(on date: Date) -> Int { day == Self.key(date) ? todayMinutes : 0 }

    static let group = "group.com.mariangasinu.readable"
    static let kind = "DailyPassage"
    static let streakKind = "ReadingStreak"

    private static var url: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?.appendingPathComponent("widget.json")
    }

    static func load() -> WidgetData {
        guard let url, let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(WidgetData.self, from: data) else { return WidgetData() }
        return decoded
    }

    func save() {
        guard let url = Self.url, let data = try? JSONEncoder().encode(self) else { return }
        try? data.write(to: url, options: .atomic)
    }

    /// The same passage all day, a different one tomorrow.
    func passage(on date: Date) -> Item? {
        guard !items.isEmpty else { return nil }
        let day = Calendar.current.ordinality(of: .day, in: .era, for: date) ?? 0
        return items[day % items.count]
    }

    /// Opens the app at that passage.
    static func link(_ id: String) -> URL { URL(string: "readable://keepsake/\(id)")! }
}
