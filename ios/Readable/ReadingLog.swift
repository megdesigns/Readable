import Foundation
import Observation

/// Time spent reading or listening, by day and by book. Kept gentle: any day with a minute
/// of reading keeps your streak going, and the daily goal is a ring to fill, not a rule.
@MainActor @Observable
final class ReadingLog {
    /// Seconds read on each day ("2026-12-01").
    private(set) var days: [String: Int]
    /// Seconds read per book per year ("2026|<book id>").
    private(set) var books: [String: Int]
    /// Minutes a day.
    var goal: Int { didSet { save() } }
    static let goals = [5, 10, 20, 30]

    private let store = UserDefaults.standard

    init() {
        days = store.dictionary(forKey: "readingDays") as? [String: Int] ?? [:]
        books = store.dictionary(forKey: "readingBooks") as? [String: Int] ?? [:]
        let g = store.integer(forKey: "dailyGoal")
        goal = g > 0 ? g : 10
    }

    private func save() {
        store.set(days, forKey: "readingDays")
        store.set(books, forKey: "readingBooks")
        store.set(goal, forKey: "dailyGoal")
    }

    static func key(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    func seconds(on date: Date) -> Int { days[Self.key(date)] ?? 0 }
    func minutes(on date: Date) -> Int { seconds(on: date) / 60 }
    func didRead(on date: Date) -> Bool { seconds(on: date) >= 60 }
    var todayMinutes: Int { minutes(on: .now) }
    var goalMet: Bool { todayMinutes >= goal }
    var todayProgress: Double { min(1, Double(seconds(on: .now)) / Double(goal * 60)) }

    /// Days in a row with some reading. Today still counts as "in a row" until it's over.
    var streak: Int {
        let cal = Calendar.current
        var day = Date.now
        if !didRead(on: day) { day = cal.date(byAdding: .day, value: -1, to: day)! }
        var n = 0
        while didRead(on: day) { n += 1; day = cal.date(byAdding: .day, value: -1, to: day)! }
        return n
    }

    /// The last seven days, oldest first, ending today.
    var week: [Date] {
        (0..<7).reversed().compactMap { Calendar.current.date(byAdding: .day, value: -$0, to: .now) }
    }

    /// Adds reading time. Returns true the moment today's goal is reached.
    @discardableResult
    func add(_ seconds: Int, book: String?) -> Bool {
        let before = goalMet
        days[Self.key(.now), default: 0] += seconds
        if let book { books["\(Calendar.current.component(.year, from: .now))|\(book)", default: 0] += seconds }
        save()
        return !before && goalMet
    }

    func reset() {
        days = [:]; books = [:]; goal = 10
        save()
    }

    // MARK: A year of reading

    func dayKeys(in year: Int) -> [String] { days.keys.filter { $0.hasPrefix("\(year)-") && (days[$0] ?? 0) >= 60 }.sorted() }
    func totalSeconds(in year: Int) -> Int { days.filter { $0.key.hasPrefix("\(year)-") }.values.reduce(0, +) }

    func longestStreak(in year: Int) -> Int {
        let cal = Calendar.current
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.calendar = cal
        var best = 0, run = 0
        var last: Date?
        for k in dayKeys(in: year) {
            guard let d = f.date(from: k) else { continue }
            if let last, cal.dateComponents([.day], from: last, to: d).day == 1 { run += 1 } else { run = 1 }
            best = max(best, run); last = d
        }
        return best
    }

    /// Book ids with the most time this year, most first.
    func topBooks(in year: Int) -> [(id: String, seconds: Int)] {
        books.compactMap { k, v in
            let parts = k.split(separator: "|", maxSplits: 1)
            guard parts.count == 2, parts[0] == "\(year)" else { return nil }
            return (String(parts[1]), v)
        }
        .sorted { $0.seconds > $1.seconds }
    }
}
