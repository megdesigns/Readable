import SwiftUI
import WidgetKit

@main
struct ReadableWidgets: WidgetBundle {
    var body: some Widget {
        DailyPassageWidget()
        StreakWidget()
    }
}

private let gold = Color(red: 0.906, green: 0.745, blue: 0.322)
private let paper = Color(red: 0.97, green: 0.95, blue: 0.91)
private let night = LinearGradient(colors: [Color(red: 0.07, green: 0.07, blue: 0.08), Color(red: 0.13, green: 0.12, blue: 0.11)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)

struct Entry: TimelineEntry {
    let date: Date
    let data: WidgetData
}

/// One entry now and one at midnight, when the passage changes. The app asks for a reload
/// whenever your highlights or streak change.
struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry {
        Entry(date: .now, data: WidgetData(items: [.init(id: "", quote: "You have power over your mind — not outside events. Realize this, and you will find strength.", source: "Meditations")], streak: 4, todayMinutes: 6, goal: 10, readToday: true, day: WidgetData.key(.now)))
    }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        let data = WidgetData.load()
        completion(data.items.isEmpty && context.isPreview ? placeholder(in: context) : Entry(date: .now, data: data))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let data = WidgetData.load()
        let midnight = Calendar.current.startOfDay(for: Calendar.current.date(byAdding: .day, value: 1, to: .now)!)
        completion(Timeline(entries: [Entry(date: .now, data: data), Entry(date: midnight, data: data)], policy: .after(midnight)))
    }
}

// MARK: - Daily passage

struct DailyPassageWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetData.kind, provider: Provider()) { entry in
            PassageView(entry: entry)
        }
        .configurationDisplayName("Daily passage")
        .description("A line you kept, back each day.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular])
    }
}

struct PassageView: View {
    @Environment(\.widgetFamily) private var family
    let entry: Entry

    var body: some View {
        let item = entry.data.passage(on: entry.date)
        Group {
            if family == .accessoryRectangular {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item?.source ?? "Readable").font(.caption2.weight(.semibold)).widgetAccentable()
                    Text(item?.quote ?? "Highlight a line and it shows up here.")
                        .font(.caption).lineLimit(3)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else if let item {
                VStack(alignment: .leading, spacing: 8) {
                    Text("“").font(.system(size: family == .systemSmall ? 30 : 40, weight: .bold, design: .serif))
                        .foregroundStyle(gold).frame(height: family == .systemSmall ? 16 : 22, alignment: .top)
                    Text(item.quote)
                        .font(.system(size: size(for: item.quote), weight: .semibold, design: .serif))
                        .foregroundStyle(paper)
                        .minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                    HStack {
                        Text(item.source).font(.caption2.weight(.medium)).foregroundStyle(paper.opacity(0.65)).lineLimit(1)
                        Spacer(minLength: 6)
                        if family != .systemSmall {
                            Text("Readable").font(.caption2.weight(.bold)).foregroundStyle(gold)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Daily passage").font(.caption.weight(.semibold)).foregroundStyle(gold)
                    Text("Highlight a line in any book and it’ll come back here, a new one each day.")
                        .font(.system(size: family == .systemSmall ? 13 : 15, weight: .medium, design: .serif))
                        .foregroundStyle(paper)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .containerBackground(for: .widget) { night }
        .widgetURL(item.map { WidgetData.link($0.id) } ?? URL(string: "readable://continue"))
    }

    private func size(for quote: String) -> CGFloat {
        let n = quote.count
        switch family {
        case .systemSmall: return n < 60 ? 15 : n < 110 ? 13 : 11
        case .systemMedium: return n < 80 ? 17 : n < 160 ? 14 : 12
        default: return n < 120 ? 22 : n < 240 ? 18 : 15
        }
    }
}

// MARK: - Streak

struct StreakWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetData.streakKind, provider: Provider()) { entry in
            StreakView(entry: entry)
        }
        .configurationDisplayName("Reading streak")
        .description("Today’s goal and how many days in a row you’ve read.")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryInline])
    }
}

struct StreakView: View {
    @Environment(\.widgetFamily) private var family
    let entry: Entry

    var body: some View {
        let d = entry.data
        let minutes = d.minutes(on: entry.date)
        let progress = d.goal > 0 ? min(1, Double(minutes) / Double(d.goal)) : 0
        Group {
            switch family {
            case .accessoryInline:
                Label(d.streak == 1 ? "1 day reading" : "\(d.streak) days reading", systemImage: "flame.fill")
            case .accessoryCircular:
                Gauge(value: progress) {
                    Image(systemName: "flame.fill")
                } currentValueLabel: {
                    Text("\(d.streak)")
                }
                .gaugeStyle(.accessoryCircular)
            default:
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill").foregroundStyle(d.streak > 0 ? gold : paper.opacity(0.4))
                        Text("Streak").foregroundStyle(paper.opacity(0.7))
                    }
                    .font(.caption.weight(.semibold))
                    Text("\(d.streak)").font(.system(size: 44, weight: .bold, design: .rounded)).foregroundStyle(paper)
                        .contentTransition(.numericText())
                    Text(d.streak == 1 ? "day in a row" : "days in a row").font(.caption).foregroundStyle(paper.opacity(0.7))
                    Spacer(minLength: 0)
                    ProgressView(value: progress).tint(gold)
                    Text(progress >= 1 ? "Goal reached" : "\(minutes) of \(d.goal) min today")
                        .font(.caption2.weight(.medium)).foregroundStyle(paper.opacity(0.7)).padding(.top, 4)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .containerBackground(for: .widget) { night }
        .widgetURL(URL(string: "readable://continue"))
    }
}
