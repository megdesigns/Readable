import AVFoundation
import StoreKit
import SwiftData
import SwiftUI

/// Settings for the first release. Books and saved items live on this iPhone.
struct AccountView: View {
    @Environment(AppModel.self) private var model
    @Environment(Account.self) private var account
    @Environment(Style.self) private var style
    @Query private var books: [Book]
    @Query private var kept: [Keepsake]
    @State private var confirmStartOver = false
    @State private var showWhatsNew = false
    @State private var sampler = AVSpeechSynthesizer()
    @Environment(\.requestReview) private var requestReview

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Text("Settings").font(.headline).foregroundStyle(style.p.ink)
                    .accessibilityAddTraits(.isHeader)
                HStack {
                    Button { model.closeAccount() } label: {
                        Icon(.arrow).rotationEffect(.degrees(180))
                            .foregroundStyle(style.p.ink)
                            .frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.press).accessibilityLabel("Back")
                    Spacer()
                }
            }
            .padding(.horizontal, 6).frame(minHeight: 52)

            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Your library, on this iPhone")
                            .font(.title2.weight(.bold)).foregroundStyle(style.p.ink)
                            .accessibilityAddTraits(.isHeader)
                        Text("Books, reading progress, highlights and notes are saved on this device. Sign-in and sync are planned for a later version.")
                            .font(.subheadline).foregroundStyle(style.p.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    HStack(spacing: 8) {
                        stat(books.count, "Books")
                        stat(kept.filter { $0.kind == .highlight }.count, "Highlights")
                        stat(kept.filter { $0.kind == .note }.count, "Notes")
                    }

                    group("Reading") {
                        Text("It is a truth universally acknowledged that a good book deserves a comfortable page.")
                            .font(.system(size: min(style.size, 26), weight: style.bold ? .semibold : .regular, design: style.font.design))
                            .lineSpacing(min(style.size, 26) * (style.spacing.multiple - 1))
                            .foregroundStyle(style.p.ink)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(16)
                            .background(style.p.bg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(style.p.line))
                            .padding(.horizontal, 12).padding(.top, 12).padding(.bottom, 4)
                            .animation(.snappy(duration: 0.25), value: style.size)
                            .accessibilityLabel("Preview of your reading style")
                        StyleControls(ruleOnTop: false).padding(.horizontal, 16)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        group("Listening") {
                            HStack {
                                Text("Speed").font(.body).foregroundStyle(style.p.ink)
                                Spacer()
                                Segmented(options: Listener.rates.map { ($0, Self.rateLabel($0)) }, selection: model.listener.rate, compact: true) {
                                    model.listener.rate = $0; Haptics.tap()
                                }
                            }
                            .padding(.horizontal, 16).frame(minHeight: 56)
                            divider
                            Menu {
                                Picker("Voice", selection: voiceChoice) {
                                    Text("Default").tag("")
                                    ForEach(Listener.deviceVoices, id: \.identifier) { v in
                                        Text(v.quality == .premium ? "\(v.name) (Premium)" : v.quality == .enhanced ? "\(v.name) (Enhanced)" : v.name)
                                            .tag(v.identifier)
                                    }
                                    #if DEBUG
                                    ForEach(Listener.voices, id: \.self) { Text("\($0) · natural, online").tag("natural:" + $0) }
                                    #endif
                                }
                            } label: {
                                row("Voice", value: voiceLabel)
                            }
                            divider
                            Button { sample() } label: {
                                HStack(spacing: 10) {
                                    Icon(.playSolid, .sm)
                                    Text("Hear a sample").font(.body)
                                    Spacer()
                                }
                                .foregroundStyle(style.p.ink)
                                .padding(.horizontal, 16).frame(minHeight: 52).contentShape(Rectangle())
                            }
                        }
                        Text("Reading aloud works offline. For more natural voices, download one in the iPhone’s Settings → Accessibility → Spoken Content → Voices.")
                            .font(.footnote).foregroundStyle(style.p.muted)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 16)
                    }

                    group("Readable") {
                        Button { showWhatsNew = true } label: { row("What’s new", value: "1.0") }
                        divider
                        Button { requestReview() } label: { row("Rate Readable") }
                        divider
                        ShareLink(item: URL(string: "https://readable.mariangasinu.com")!,
                                  message: Text("I’ve been reading with Readable.")) { row("Share Readable") }
                        divider
                        Link(destination: URL(string: "https://readable.mariangasinu.com/support")!) {
                            row("Help & feedback")
                        }
                        divider
                        Link(destination: URL(string: "https://readable.mariangasinu.com/privacy")!) {
                            row("Privacy policy")
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        group("Your data") {
                            Button { confirmStartOver = true } label: {
                                Text("Erase all data")
                                    .font(.body).foregroundStyle(Color(hex: style.theme.isDark ? 0xFF6369 : 0xCE2C31))
                                    .frame(maxWidth: .infinity, minHeight: 52)
                                    .contentShape(Rectangle())
                            }
                        }
                        Text("Nothing leaves this iPhone. Removing Readable also removes everything in it.")
                            .font(.footnote).foregroundStyle(style.p.muted)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 16)
                    }

                    Text("Readable \(version)")
                        .font(.footnote).foregroundStyle(style.p.muted)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.press(0.98))
                .padding(.horizontal, 16).padding(.top, 16).padding(.bottom, 48)
            }
            .scrollIndicators(.hidden)
        }
        .confirmationDialog("Erase all data?", isPresented: $confirmStartOver, titleVisibility: .visible) {
            Button("Erase everything", role: .destructive) {
                model.startOver(style: style, account: account)
            }
        } message: {
            Text("Removes every book, highlight, note and setting on this iPhone. This can’t be undone.")
        }
        .sheet(isPresented: $showWhatsNew) { WhatsNewSheet() }
    }

    private func stat(_ count: Int, _ title: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(count)").font(.title3.weight(.semibold)).monospacedDigit()
            Text(title).font(.footnote).foregroundStyle(style.p.muted)
        }
        .foregroundStyle(style.p.ink)
        .padding(.horizontal, 14).padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(style.p.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(style.p.line))
        .accessibilityElement(children: .combine)
    }

    private func group<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.footnote.weight(.medium)).foregroundStyle(style.p.muted)
                .padding(.leading, 16).accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) { content() }
                .background(style.p.surface, in: RoundedRectangle(cornerRadius: 18))
                .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(style.p.line))
        }
    }

    private func row(_ title: String, value: String? = nil) -> some View {
        HStack(spacing: 10) {
            Text(title).font(.body).foregroundStyle(style.p.ink)
            Spacer()
            if let value { Text(value).font(.body).foregroundStyle(style.p.muted) }
            Icon(.arrow, .sm).foregroundStyle(style.p.muted)
        }
        .padding(.horizontal, 16).frame(minHeight: 52).contentShape(Rectangle())
    }

    private static func rateLabel(_ r: Double) -> String {
        (r == r.rounded() ? String(Int(r)) : String(format: "%g", r)) + "×"
    }

    /// One choice across the iPhone's voices (and, in test builds, the online ones).
    private var voiceChoice: Binding<String> {
        Binding {
            let l = model.listener
            if l.voice != Listener.systemVoice { return "natural:" + l.voice }
            return l.deviceVoice ?? ""
        } set: { tag in
            let l = model.listener
            if tag.hasPrefix("natural:") { l.voice = String(tag.dropFirst(8)); return }
            l.deviceVoice = tag.isEmpty ? nil : tag
            l.voice = Listener.systemVoice
            sample()
        }
    }

    private var voiceLabel: String {
        let l = model.listener
        return l.voice != Listener.systemVoice ? l.voice : l.deviceVoiceName
    }

    /// A line in the chosen iPhone voice and speed.
    private func sample() {
        sampler.stopSpeaking(at: .immediate)
        let u = AVSpeechUtterance(string: "This is how Readable will sound when it reads to you.")
        if let id = model.listener.deviceVoice, let v = AVSpeechSynthesisVoice(identifier: id) { u.voice = v }
        let natural = AVSpeechUtteranceDefaultSpeechRate, r = Float(model.listener.rate)
        u.rate = r >= 1 ? natural + (r - 1) * (AVSpeechUtteranceMaximumSpeechRate - natural) * 0.5 : natural * r
        sampler.speak(u)
    }

    private var divider: some View { Rectangle().fill(style.p.line).frame(height: 1) }

    private var version: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] as? String ?? "1.0") (\(info?["CFBundleVersion"] as? String ?? "1"))"
    }
}

/// The same notes as the website changelog, laid out the same way.
private struct WhatsNewSheet: View {
    @Environment(Style.self) private var style
    @Environment(\.dismiss) private var dismiss

    private struct Note: Identifiable {
        let month: String
        let date: String
        let version: String
        let status: String
        let title: String
        let summary: String
        let items: [(String, String)]
        let footnote: String
        var id: String { version }
    }

    private let notes: [Note] = [
        Note(
            month: "December 2026",
            date: "December 3",
            version: "Version 1.0 (1)",
            status: "First test build",
            title: "Rediscover the joy of reading.",
            summary: "The first iPhone build has been uploaded for testing. It’s an early version, and your feedback will help decide what we refine next.",
            items: [
                ("Read your own files.", "Add a text-based PDF or text file and move through it one passage at a time."),
                ("Keep what matters.", "Highlight a line, write a note, bookmark a passage, and return to it later."),
                ("Listen offline.", "Hear passages with your iPhone’s built-in voice while you read or have the screen locked."),
                ("Make it comfortable.", "Adjust the type and background to suit the way you like to read."),
            ],
            footnote: "This is a test build, not an App Store release. We’ll share access with testers after the build checks are complete."
        ),
    ]

    private var gold: Color { Color(hex: 0xE7BE52) }
    private var months: [(String, [Note])] {
        var order: [String] = []
        var grouped: [String: [Note]] = [:]
        for note in notes {
            if grouped[note.month] == nil { order.append(note.month) }
            grouped[note.month, default: []].append(note)
        }
        return order.map { ($0, grouped[$0] ?? []) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                intro
                VStack(alignment: .leading, spacing: 36) {
                    ForEach(months, id: \.0) { month, notes in
                        monthBlock(month, notes)
                    }
                }
                .padding(.top, 40)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 48)
        }
        .scrollIndicators(.hidden)
        .background(style.p.bg)
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack {
                Spacer()
                Button { dismiss() } label: {
                    Icon(.close).foregroundStyle(style.p.ink).frame(width: 44, height: 44)
                }
                .buttonStyle(.press)
                .accessibilityLabel("Close")
            }
            .padding(.trailing, 8)
            .background(style.p.bg)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(style.p.bg)
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Circle().fill(gold).frame(width: 8, height: 8)
                Text("Readable for iPhone · In testing")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(style.p.ink)
            }
            .padding(.leading, 12).padding(.trailing, 14).padding(.vertical, 7)
            .background(style.p.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(style.p.line))

            (Text("Changelog").foregroundStyle(style.p.ink) + Text(".").foregroundStyle(gold))
                .font(.custom("InstrumentSerif-Regular", size: 58))
                .padding(.top, 18)
                .accessibilityAddTraits(.isHeader)

            Text("What’s changing in Readable, one test build at a time. We’ll add new notes here as features improve and fixes go out to testers.")
                .font(.system(size: 16))
                .foregroundStyle(style.p.muted)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 14)
        }
    }

    private func monthBlock(_ month: String, _ notes: [Note]) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(month)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(style.p.ink)
                .padding(.leading, 28)
                .overlay(alignment: .leading) {
                    Circle().fill(style.p.ink).frame(width: 11, height: 11)
                        .overlay(Circle().strokeBorder(style.p.bg, lineWidth: 3))
                        .background(Circle().fill(style.p.bg).padding(-2))
                }
            VStack(spacing: 16) {
                ForEach(notes) { noteCard($0) }
            }
            .padding(.leading, 28)
        }
        .overlay(alignment: .leading) {
            Rectangle().fill(style.p.line2).frame(width: 1).padding(.leading, 5).padding(.top, 14)
        }
    }

    private func noteCard(_ note: Note) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Text(note.date).font(.system(size: 14, weight: .semibold)).foregroundStyle(style.p.ink)
                Text(note.version)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(style.p.muted)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .overlay(Capsule().strokeBorder(style.p.line2))
                Spacer(minLength: 0)
            }

            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 14) {
                    Text(note.status)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(style.theme.isDark ? gold : Color(hex: 0x70551B))
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(style.theme.isDark ? Color(hex: 0x3A3018) : Color(hex: 0xF6ECCF), in: Capsule())
                    Text(note.title)
                        .font(.custom("InstrumentSerif-Regular", size: 34))
                        .foregroundStyle(style.p.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                mark
            }
            .padding(.top, 18)

            Text(note.summary)
                .font(.system(size: 15))
                .foregroundStyle(style.p.muted)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 18)

            VStack(alignment: .leading, spacing: 13) {
                ForEach(note.items, id: \.0) { title, detail in
                    HStack(alignment: .top, spacing: 10) {
                        Circle().fill(gold).frame(width: 7, height: 7).padding(.top, 7)
                        (Text(title).fontWeight(.semibold).foregroundStyle(style.p.ink)
                         + Text(" " + detail).foregroundStyle(style.p.muted))
                            .font(.system(size: 15))
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.top, 22)
            .overlay(alignment: .top) { Rectangle().fill(style.p.line).frame(height: 1) }

            Rectangle().fill(style.p.line).frame(height: 1).padding(.top, 22)
            Text(note.footnote)
                .font(.system(size: 13))
                .foregroundStyle(style.p.muted.opacity(0.85))
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 16)
        }
        .padding(20)
        .background(style.p.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(style.p.line))
        .accessibilityElement(children: .combine)
    }

    private var mark: some View {
        let dark = style.theme.isDark
        let image = Image("Logo").resizable()
        return Group {
            if dark { image.colorInvert() } else { image }
        }
        .frame(width: 38, height: 38)
        .accessibilityHidden(true)
    }
}
