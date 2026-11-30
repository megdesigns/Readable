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
                        Button { model.showStyle = true } label: {
                            row("Reading style", value: "\(style.theme.label) · \(Int(style.size))")
                        }
                        divider
                        #if DEBUG
                        Menu {
                            Picker("Voice", selection: Bindable(model.listener).voice) {
                                Text("This iPhone (offline)").tag(Listener.systemVoice)
                                ForEach(Listener.voices, id: \.self) { Text($0).tag($0) }
                            }
                        } label: {
                            row("Listening voice", value: model.listener.voice == Listener.systemVoice ? "iPhone" : model.listener.voice)
                        }
                        #else
                        HStack {
                            Text("Listening voice").foregroundStyle(style.p.ink)
                            Spacer()
                            Text("This iPhone (offline)").foregroundStyle(style.p.muted)
                        }
                        .font(.body).padding(.horizontal, 16).frame(minHeight: 52)
                        #endif
                    }
                    #if DEBUG
                    Text("Natural voices send each passage you play to Readable’s voice service. The iPhone voice works offline.")
                        .font(.footnote).foregroundStyle(style.p.muted)
                        .padding(.horizontal, 16).padding(.top, -20)
                    #endif

                    group("About") {
                        Link(destination: URL(string: "https://readable.mariangasinu.com/privacy")!) {
                            row("Privacy policy")
                        }
                        divider
                        Link(destination: URL(string: "https://readable.mariangasinu.com/support")!) {
                            row("Help & feedback")
                        }
                    }

                    #if DEBUG
                    group("Testing") {
                        Button { confirmStartOver = true } label: {
                            Text("Start over as a new user")
                                .font(.body).foregroundStyle(Color(hex: 0xE5484D))
                                .frame(maxWidth: .infinity, minHeight: 52)
                                .contentShape(Rectangle())
                        }
                    }
                    #endif

                    Text("Readable \(version)")
                        .font(.footnote).foregroundStyle(style.p.muted)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.press(0.98))
                .padding(.horizontal, 16).padding(.top, 16).padding(.bottom, 48)
            }
            .scrollIndicators(.hidden)
        }
        .confirmationDialog("Start over as a new user?", isPresented: $confirmStartOver, titleVisibility: .visible) {
            #if DEBUG
            Button("Erase everything", role: .destructive) {
                model.startOver(style: style, account: account)
            }
            #endif
        } message: {
            Text("Removes every book, highlight, note and setting on this iPhone. Only in test builds.")
        }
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

    private var divider: some View { Rectangle().fill(style.p.line).frame(height: 1) }

    private var version: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] as? String ?? "1.0") (\(info?["CFBundleVersion"] as? String ?? "1"))"
    }
}
