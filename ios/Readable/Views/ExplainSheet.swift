import SwiftUI
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Selected words to explain, with the passage around them for context.
struct ExplainRequest: Identifiable {
    let id = UUID()
    let quote: String
    let passage: String
    let book: String
    var bookID = ""
    var index = 0

    /// A word or short phrase can be kept in Words; longer selections are only explained.
    var isWord: Bool { quote.split(whereSeparator: \.isWhitespace).count <= 4 }
    /// The selection without stray punctuation or spaces at the ends.
    var term: String { quote.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)) }
}

enum Explainer {
    /// Apple Intelligence runs on this iPhone, so nothing you read is sent anywhere.
    static var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) { return SystemLanguageModel.default.isAvailable }
        #endif
        return false
    }
}

/// "Explain": a plain-English take on the selected words, written on the device.
struct ExplainSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(Style.self) private var style
    let request: ExplainRequest
    @State private var answer = ""
    @State private var failed = false
    @State private var done = false
    @State private var saved = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SheetHeader(title: "Explain")
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 10) {
                        Rectangle().fill(style.p.mark).frame(width: 2)
                        Text(request.quote).font(.system(.body, design: .serif)).foregroundStyle(style.p.ink)
                            .lineLimit(6)
                    }
                    .fixedSize(horizontal: false, vertical: true)

                    if failed {
                        Text("Couldn’t explain this right now. Try again in a moment.")
                            .font(.body).foregroundStyle(style.p.muted)
                    } else if answer.isEmpty {
                        HStack(spacing: 10) {
                            ProgressView().tint(style.p.muted)
                            Text("Thinking…").font(.body).foregroundStyle(style.p.muted)
                        }
                    } else {
                        Text(answer).font(.body).foregroundStyle(style.p.ink)
                            .lineSpacing(4)
                            .textSelection(.enabled)
                            .animation(.easeOut(duration: 0.15), value: answer)
                    }

                    if done && request.isWord {
                        Button {
                            model.toggleWord(request, meaning: answer)
                            withAnimation(.snappy(duration: 0.2)) { saved = model.savedWord(request) != nil }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: saved ? "checkmark" : "bookmark")
                                    .font(.system(size: 15, weight: .semibold))
                                Text(saved ? "Saved to Words" : "Save to Words")
                            }
                            .font(.headline).foregroundStyle(saved ? style.p.ink : style.p.onInk)
                            .frame(maxWidth: .infinity, minHeight: 50)
                            .background(saved ? style.p.surface3 : style.p.ink, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(saved ? style.p.line2 : .clear))
                            .contentTransition(.opacity)
                        }
                        .buttonStyle(.press)
                        .accessibilityHint(saved ? "Removes it from Words in Saved" : "Keeps the word and its meaning in Saved")
                    }

                    if done || failed {
                        Label("Written by Apple Intelligence on this iPhone. It can make mistakes.", systemImage: "apple.intelligence")
                            .font(.footnote).foregroundStyle(style.p.muted)
                    }
                }
                .padding(.top, 8).padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
        }
        .padding(.horizontal, 16).padding(.top, 8)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(style.p.surface2)
        .task { saved = model.savedWord(request) != nil; await explain() }
    }

    private func explain() async {
        #if canImport(FoundationModels)
        guard #available(iOS 26.0, *) else { failed = true; return }
        let words = request.quote.split(whereSeparator: \.isWhitespace).count
        let ask = words <= 3
            ? "What does “\(request.quote)” mean as it is used here? Give a short definition and, if helpful, a plainer word or phrase."
            : "Explain this in plain, modern English: “\(request.quote)”"
        let session = LanguageModelSession(instructions: """
            You help someone reading a book understand what they just read. Answer in two to four short \
            sentences of plain English. No preamble, no headings, no lists. Don't add opinions or spoilers.
            """)
        let prompt = """
            Book: \(request.book)
            Surrounding passage: \(request.passage.prefix(1500))

            \(ask)
            """
        do {
            for try await part in session.streamResponse(to: prompt) {
                answer = part.content
            }
            done = true
        } catch {
            if answer.isEmpty { failed = true } else { done = true }
        }
        #else
        failed = true
        #endif
    }
}
