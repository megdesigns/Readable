import SwiftUI

/// Public-domain books that come with Readable, so a new library has something to open,
/// highlight and listen to straight away. The texts are in `Starters/`, made from Project
/// Gutenberg editions by `Tools/clean-gutenberg.py`. More can be added to `all`.
enum Starters {
    struct Info {
        let file: String
        let title: String
        let author: String
        let bg: UInt32
        let ink: UInt32
        let accent: UInt32
        let mark: String
    }

    static let all: [Info] = [
        Info(file: "meditations", title: "Meditations", author: "Marcus Aurelius",
             bg: 0x7A3B2E, ink: 0xF6E9D8, accent: 0xE7B97A, mark: "laurel.leading"),
        Info(file: "gatsby", title: "The Great Gatsby", author: "F. Scott Fitzgerald",
             bg: 0x142445, ink: 0xF3E6C4, accent: 0xD9B45A, mark: "sparkle"),
        Info(file: "sherlock", title: "The Adventures of Sherlock Holmes", author: "Arthur Conan Doyle",
             bg: 0x1F3B2F, ink: 0xEEF0E4, accent: 0xC9A86A, mark: "magnifyingglass"),
    ]

    private static let key = "seededStarters"

    /// True on a first install (or after "Erase all data"), until the books have been added.
    static var needed: Bool { !UserDefaults.standard.bool(forKey: key) }
    static func markDone() { UserDefaults.standard.set(true, forKey: key) }

    /// Reads a bundled text into a book. Runs off the main thread.
    static func read(_ info: Info) -> ImportedBook? {
        guard let url = Bundle.main.url(forResource: info.file, withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        let (passages, start) = TextProcessing.layout(text)
        guard !passages.isEmpty else { return nil }
        return ImportedBook(title: info.title, author: info.author, text: text, cover: nil, passages: passages, start: start)
    }

    @MainActor static func cover(_ info: Info) -> Data? {
        let renderer = ImageRenderer(content: StarterCover(info: info))
        renderer.scale = 3
        return renderer.uiImage?.jpegData(compressionQuality: 0.85)
    }
}

/// A simple typographic cover: colour, title, a small mark and the author.
private struct StarterCover: View {
    let info: Starters.Info

    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Color(hex: info.accent)).frame(height: 1.5).padding(.horizontal, 18)
            Spacer(minLength: 10)
            Text(info.title)
                .font(.system(size: info.title.count > 20 ? 13 : 15, weight: .semibold, design: .serif))
                .multilineTextAlignment(.center)
                .foregroundStyle(Color(hex: info.ink))
                .lineSpacing(1)
                .lineLimit(4)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 12)
            Image(systemName: info.mark)
                .font(.system(size: 18, weight: .regular))
                .foregroundStyle(Color(hex: info.accent))
                .padding(.vertical, 14)
            Text(info.author.uppercased())
                .font(.system(size: 7, weight: .semibold))
                .tracking(1.1)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 12)
                .foregroundStyle(Color(hex: info.ink).opacity(0.8))
            Spacer(minLength: 10)
            Rectangle().fill(Color(hex: info.accent)).frame(height: 1.5).padding(.horizontal, 18)
        }
        .padding(.vertical, 18)
        .frame(width: 120, height: 160)
        .background(Color(hex: info.bg))
    }
}
