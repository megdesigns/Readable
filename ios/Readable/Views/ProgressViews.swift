import SwiftData
import SwiftUI

/// Today's reading on Home: a ring for the daily goal, the streak, and the last seven days.
struct TodayCard: View {
    @Environment(AppModel.self) private var model
    @Environment(Style.self) private var style

    var body: some View {
        let log = model.log
        Button { model.showProgress = true } label: {
            HStack(spacing: 14) {
                GoalRing(progress: log.todayProgress, size: 52, line: 5) {
                    Text("\(log.todayMinutes)").font(.headline.weight(.bold)).monospacedDigit()
                        .foregroundStyle(style.p.ink)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(log.goalMet ? "Goal reached today" : "\(log.todayMinutes) of \(log.goal) min today")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(style.p.ink)
                    HStack(spacing: 5) {
                        Image(systemName: "flame.fill").font(.footnote)
                            .foregroundStyle(log.streak > 0 ? style.p.mark : style.p.muted)
                        Text(log.streak == 1 ? "1 day in a row" : log.streak > 1 ? "\(log.streak) days in a row" : "Start a streak today")
                            .font(.footnote).foregroundStyle(style.p.muted)
                    }
                }
                Spacer(minLength: 8)
                WeekDots()
            }
            .padding(14)
            .background(style.p.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(style.p.line))
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(0.98))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Today: \(log.todayMinutes) of \(log.goal) minutes. Streak: \(log.streak) days.")
        .accessibilityHint("Shows your reading")
    }
}

/// The last seven days, a dot for each day you read.
private struct WeekDots: View {
    @Environment(AppModel.self) private var model
    @Environment(Style.self) private var style

    var body: some View {
        HStack(spacing: 5) {
            ForEach(model.log.week, id: \.self) { day in
                let read = model.log.didRead(on: day)
                let today = Calendar.current.isDateInToday(day)
                VStack(spacing: 4) {
                    Circle()
                        .fill(read ? style.p.mark : style.p.surface3)
                        .overlay(Circle().strokeBorder(today ? style.p.ink : .clear, lineWidth: 1.5))
                        .frame(width: 10, height: 10)
                    Text(day.formatted(.dateTime.weekday(.narrow))).font(.system(size: 9, weight: .medium))
                        .foregroundStyle(today ? style.p.ink : style.p.muted)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

struct GoalRing<Label: View>: View {
    @Environment(Style.self) private var style
    let progress: Double
    var size: CGFloat = 52
    var line: CGFloat = 5
    @ViewBuilder var label: () -> Label

    var body: some View {
        ZStack {
            Circle().stroke(style.p.surface3, lineWidth: line)
            Circle().trim(from: 0, to: progress)
                .stroke(style.p.mark, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.snappy(duration: 0.4), value: progress)
            label()
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Your reading

/// Goal, streaks and this year's numbers, with a recap to share.
struct ProgressSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(Style.self) private var style
    @Query private var books: [Book]
    @Query private var kept: [Keepsake]
    @State private var showRecap = false

    private var year: Int { Calendar.current.component(.year, from: .now) }

    var body: some View {
        let log = model.log
        VStack(spacing: 0) {
            SheetHeader(title: "Your reading").padding(.horizontal, 16)
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    HStack(spacing: 18) {
                        GoalRing(progress: log.todayProgress, size: 92, line: 8) {
                            VStack(spacing: 0) {
                                Text("\(log.todayMinutes)").font(.title.weight(.bold)).monospacedDigit()
                                Text("of \(log.goal) min").font(.caption).foregroundStyle(style.p.muted)
                            }
                            .foregroundStyle(style.p.ink)
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            Text(log.goalMet ? "You reached today’s goal" : "Today")
                                .font(.headline).foregroundStyle(style.p.ink)
                            Text("Time counts while a book is open and pages are turning, or while Readable reads to you.")
                                .font(.footnote).foregroundStyle(style.p.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Daily goal, minutes").font(.body).foregroundStyle(style.p.ink)
                            Spacer()
                            Segmented(options: ReadingLog.goals.map { ($0, "\($0)") }, selection: log.goal, compact: true) {
                                log.goal = $0; Haptics.tap(); model.refreshWidgets()
                            }
                        }
                        .padding(.horizontal, 16).frame(minHeight: 56)
                        .background(style.p.surface, in: RoundedRectangle(cornerRadius: 18))
                        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(style.p.line))
                    }

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        tile("\(log.streak)", log.streak == 1 ? "day in a row" : "days in a row", icon: "flame.fill")
                        tile("\(log.longestStreak(in: year))", "longest streak in \(year)", icon: "trophy.fill")
                        tile("\(log.dayKeys(in: year).count)", "days read in \(year)", icon: "calendar")
                        tile(Self.duration(log.totalSeconds(in: year)), "reading in \(year)", icon: "clock.fill")
                    }

                    Button { showRecap = true } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "sparkles").font(.title3).foregroundStyle(style.p.mark)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Your \(String(year)) in reading").font(.headline).foregroundStyle(style.p.ink)
                                Text("Books and hours, as a card to share.")
                                    .font(.footnote).foregroundStyle(style.p.muted)
                            }
                            Spacer()
                            Icon(.arrow, .sm).foregroundStyle(style.p.muted)
                        }
                        .padding(16)
                        .background(style.p.surface, in: RoundedRectangle(cornerRadius: 18))
                        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(style.p.line))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.press(0.98))
                }
                .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
        }
        .padding(.top, 8)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(style.p.surface2)
        .sheet(isPresented: $showRecap) { RecapSheet(recap: Recap(year: year, log: log, books: books, kept: kept)) }
    }

    private func tile(_ value: String, _ label: String, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon).font(.footnote).foregroundStyle(style.p.mark)
            Text(value).font(.title2.weight(.bold)).monospacedDigit().foregroundStyle(style.p.ink)
            Text(label).font(.footnote).foregroundStyle(style.p.muted).lineLimit(2)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(style.p.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(style.p.line))
        .accessibilityElement(children: .combine)
    }

    static func duration(_ seconds: Int) -> String {
        let m = seconds / 60
        return m < 60 ? "\(m) min" : m < 600 ? String(format: "%.1f h", Double(m) / 60) : "\(m / 60) h"
    }
}

// MARK: - Year in reading

/// The numbers on a year's card. Plain values, so it renders the same to an image.
struct Recap {
    let year: Int
    let seconds: Int
    let days: Int
    let longest: Int
    let finished: [String]
    let topBook: String?
    let highlights: Int
    let notes: Int
    /// Saved lines you can put on the card: this year's first, newest first.
    let quotes: [Quote]

    struct Quote: Identifiable, Equatable {
        let id: String
        let text: String
        let source: String
        let kind: Keepsake.Kind
    }

    @MainActor init(year: Int, log: ReadingLog, books: [Book], kept: [Keepsake]) {
        let cal = Calendar.current
        func inYear(_ d: Date?) -> Bool { d.map { cal.component(.year, from: $0) == year } ?? false }
        self.year = year
        seconds = log.totalSeconds(in: year)
        days = log.dayKeys(in: year).count
        longest = log.longestStreak(in: year)
        finished = books.filter { inYear($0.finishedAt) }.sorted { $0.finishedAt! < $1.finishedAt! }.map(\.title)
        let titles = Dictionary(books.map { ($0.id, $0.title) }, uniquingKeysWith: { a, _ in a })
        let top = log.topBooks(in: year).first { titles[$0.id] != nil }
        let topTitle = top.flatMap { titles[$0.id] }
        topBook = topTitle
        let thisYear = kept.filter { inYear($0.createdAt) }
        highlights = thisYear.filter { $0.kind == .highlight }.count
        notes = thisYear.filter { $0.kind == .note }.count
        quotes = kept
            .filter { $0.kind != .word && !$0.shareQuote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .sorted { (inYear($0.createdAt) ? 1 : 0, $0.createdAt) > (inYear($1.createdAt) ? 1 : 0, $1.createdAt) }
            .map { Quote(id: $0.id, text: $0.shareQuote, source: $0.bookTitle, kind: $0.kind) }
    }
}

struct RecapCard: View {
    let recap: Recap
    let backdrop: ShareBackdrop
    var quote: Recap.Quote? = nil

    static let width: CGFloat = 360
    static let height: CGFloat = 640

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("My \(String(recap.year))").font(.system(size: 17, weight: .semibold)).foregroundStyle(backdrop.accent)
            Text("in reading").font(.system(size: 40, weight: .bold, design: .serif)).foregroundStyle(backdrop.ink)
                .padding(.bottom, 28)
            HStack(alignment: .top, spacing: 0) {
                number(ProgressSheet.duration(recap.seconds), "reading")
                number("\(recap.days)", recap.days == 1 ? "day" : "days")
                number("\(recap.longest)", "best streak")
            }
            .padding(.bottom, 24)
            if !recap.finished.isEmpty {
                label(recap.finished.count == 1 ? "1 book finished" : "\(recap.finished.count) books finished")
                Text(recap.finished.prefix(4).joined(separator: "\n") + (recap.finished.count > 4 ? "\n+ \(recap.finished.count - 4) more" : ""))
                    .font(.system(size: 17, weight: .semibold, design: .serif)).foregroundStyle(backdrop.ink)
                    .lineSpacing(3).padding(.bottom, 20)
            } else if let top = recap.topBook {
                label("Most read")
                Text(top).font(.system(size: 19, weight: .semibold, design: .serif)).foregroundStyle(backdrop.ink)
                    .lineLimit(2).padding(.bottom, 20)
            }
            if recap.highlights + recap.notes > 0 {
                label("Kept")
                Text([recap.highlights > 0 ? "\(recap.highlights) highlight\(recap.highlights == 1 ? "" : "s")" : nil,
                      recap.notes > 0 ? "\(recap.notes) note\(recap.notes == 1 ? "" : "s")" : nil]
                    .compactMap { $0 }.joined(separator: " · "))
                    .font(.system(size: 17, weight: .semibold)).foregroundStyle(backdrop.ink).padding(.bottom, 20)
            }
            Spacer(minLength: 12)
            if let line = quote {
                HStack(spacing: 12) {
                    Rectangle().fill(backdrop.accent).frame(width: 2)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("“\(line.text)”").font(.system(size: 16, weight: .medium, design: .serif))
                            .foregroundStyle(backdrop.ink).lineLimit(6)
                        Text(line.source).font(.system(size: 12, weight: .medium)).foregroundStyle(backdrop.ink.opacity(0.7))
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 20)
            }
            HStack {
                Spacer()
                Text("Readable").font(.system(size: 12, weight: .bold)).foregroundStyle(backdrop.accent)
            }
        }
        .padding(28)
        .frame(width: Self.width, height: Self.height, alignment: .topLeading)
        .background { BackdropFill(backdrop: backdrop) }
        .clipped()
    }

    private func number(_ value: String, _ caption: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.system(size: 26, weight: .bold)).monospacedDigit().foregroundStyle(backdrop.ink)
                .minimumScaleFactor(0.6).lineLimit(1)
            Text(caption).font(.system(size: 12, weight: .medium)).foregroundStyle(backdrop.ink.opacity(0.7))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func label(_ s: String) -> some View {
        Text(s.uppercased()).font(.system(size: 11, weight: .semibold)).tracking(1)
            .foregroundStyle(backdrop.accent).padding(.bottom, 6)
    }
}

/// Pick a background and share the year as a story-sized picture.
struct RecapSheet: View {
    @Environment(Style.self) private var style
    let recap: Recap
    @AppStorage("recapBackdrop") private var backdrop: ShareBackdrop = .twilight
    @AppStorage("recapShowQuote") private var showQuote = false
    @State private var quoteID: String?
    @State private var showAllQuotes = false
    @State private var image: UIImage?

    /// The line on the card, if you chose to add one.
    private var quote: Recap.Quote? {
        guard showQuote else { return nil }
        return recap.quotes.first { $0.id == quoteID } ?? recap.quotes.first
    }

    private struct RenderKey: Equatable { let backdrop: ShareBackdrop; let quote: Recap.Quote? }

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: "Your \(String(recap.year))").padding(.horizontal, 16)
            ScrollView {
                VStack(spacing: 16) {
                    let scale: CGFloat = 0.62
                    RecapCard(recap: recap, backdrop: backdrop, quote: quote)
                        .scaleEffect(scale)
                        .frame(width: RecapCard.width * scale, height: RecapCard.height * scale)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(style.p.line))
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Your \(String(recap.year)) in reading")
                    BackdropPicker(selection: $backdrop)
                    if recap.seconds < 60 {
                        Text("Read for a while and this card fills in.")
                            .font(.footnote).foregroundStyle(style.p.muted)
                    }
                    if !recap.quotes.isEmpty { quotePicker }
                }
                .padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 16)
            }
            .scrollIndicators(.hidden)
            if let image {
                HStack(spacing: 10) {
                    SaveImageButton(image: image)
                    ShareLink(item: Image(uiImage: image), preview: SharePreview("My \(String(recap.year)) in reading", image: Image(uiImage: image))) {
                        Text("Share").font(.headline).foregroundStyle(style.p.onInk)
                            .frame(maxWidth: .infinity, minHeight: 50)
                            .background(style.p.ink, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.press)
                }
                .padding(.horizontal, 16).padding(.bottom, 8)
            }
        }
        .padding(.top, 8)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(style.p.surface2)
        .task(id: RenderKey(backdrop: backdrop, quote: quote)) {
            let r = ImageRenderer(content: RecapCard(recap: recap, backdrop: backdrop, quote: quote))
            r.scale = 3
            image = r.uiImage
        }
    }

    /// Off by default. On: pick one of your saved lines for the bottom of the card.
    private var quotePicker: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Add a quote").font(.body.weight(.semibold)).foregroundStyle(style.p.ink)
                    Text("Pick a line from your saved").font(.footnote).foregroundStyle(style.p.muted)
                }
                Spacer()
                Toggle("Add a quote", isOn: $showQuote.animation(.snappy(duration: 0.2)))
                    .labelsHidden().tint(style.p.ink)
                    .onChange(of: showQuote) { Haptics.tap() }
            }
            .padding(14)
            if showQuote {
                let selected = quote?.id
                let shown = showAllQuotes ? recap.quotes : Array(recap.quotes.prefix(5))
                ForEach(shown) { q in
                    Divider().overlay(style.p.line)
                    Button {
                        withAnimation(.snappy(duration: 0.2)) { quoteID = q.id }
                        Haptics.tap()
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("“\(q.text)”").font(.system(.subheadline, design: .serif))
                                    .foregroundStyle(style.p.ink).lineLimit(3).multilineTextAlignment(.leading)
                                Text("\(q.kind.one) · \(q.source)").font(.caption).foregroundStyle(style.p.muted).lineLimit(1)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: selected == q.id ? "checkmark.circle.fill" : "circle")
                                .font(.title3).foregroundStyle(selected == q.id ? style.p.ink : style.p.line2)
                        }
                        .padding(14)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected == q.id ? .isSelected : [])
                }
                if recap.quotes.count > 5 {
                    Divider().overlay(style.p.line)
                    Button(showAllQuotes ? "Show fewer" : "Show all \(recap.quotes.count)") {
                        withAnimation(.snappy(duration: 0.2)) { showAllQuotes.toggle() }
                    }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(style.p.ink)
                    .frame(maxWidth: .infinity).padding(14)
                }
            }
        }
        .background(style.p.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(style.p.line))
    }
}

/// The row of background swatches used by the share and recap sheets.
struct BackdropPicker: View {
    @Environment(Style.self) private var style
    @Binding var selection: ShareBackdrop
    var font: ReadingFont = .serif

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                ForEach(ShareBackdrop.allCases) { b in
                    Button { withAnimation(.snappy(duration: 0.2)) { selection = b }; Haptics.tap() } label: {
                        VStack(spacing: 6) {
                            Text("Aa").font(.system(size: 15, weight: .semibold, design: font.design))
                                .foregroundStyle(b.ink)
                                .frame(width: 48, height: 48)
                                .background { BackdropFill(backdrop: b).clipShape(Circle()) }
                                .overlay(Circle().strokeBorder(Color.gray.opacity(0.35)))
                                .padding(3)
                                .overlay(Circle().strokeBorder(selection == b ? style.p.ink : .clear, lineWidth: 2))
                            Text(b.label).font(.footnote.weight(selection == b ? .semibold : .regular))
                                .foregroundStyle(selection == b ? style.p.ink : style.p.muted)
                        }
                    }
                    .buttonStyle(.press)
                    .accessibilityLabel(b.label + " background")
                    .accessibilityAddTraits(selection == b ? .isSelected : [])
                }
            }
            .padding(.horizontal, 2).padding(.vertical, 2)
        }
    }
}
