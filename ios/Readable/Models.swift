import Foundation
import SwiftData

// Every property has a default and nothing is marked unique, so this model can sync
// through iCloud (CloudKit) as soon as the app is signed with a team that has it enabled.

@Model
final class Book {
    var id: String = UUID().uuidString
    var title: String = ""
    var author: String = ""
    var addedAt: Date = Date()
    var openedAt: Date?
    /// When you reached the last passage, for your year in reading.
    var finishedAt: Date?
    var position: Int = 0
    var passageCount: Int = 0
    @Attribute(.externalStorage) var textData: Data?
    @Attribute(.externalStorage) var cover: Data?

    init(title: String, author: String, text: String, cover: Data?, passageCount: Int) {
        self.title = title
        self.author = author
        self.textData = Data(text.utf8)
        self.cover = cover
        self.passageCount = passageCount
    }

    var text: String { textData.flatMap { String(data: $0, encoding: .utf8) } ?? "" }
    var byline: String { author.isEmpty ? "Added by you" : author }
    var lastTouched: Date { openedAt ?? addedAt }

    enum Status: String, CaseIterable { case reading, new, finished }

    var status: Status {
        if openedAt == nil { return .new }
        if passageCount > 0 && position >= passageCount - 1 { return .finished }
        return .reading
    }

    var progress: Int { passageCount > 0 ? Int((Double(position + 1) / Double(passageCount) * 100).rounded()) : 0 }
}

extension Book.Status {
    var label: String { rawValue.capitalized }
}

/// Anything you keep from a passage: a like, a bookmark, a highlight, a note, or a word
/// you looked up (the word in `quote`, its meaning in `note`).
@Model
final class Keepsake {
    var id: String = UUID().uuidString
    var kindRaw: String = Kind.liked.rawValue
    var bookID: String = ""
    var bookTitle: String = ""
    var chapter: String = ""
    var index: Int = 0
    var passage: String = ""
    /// Highlight range inside `passage` (UTF-16 offsets).
    var start: Int = 0
    var end: Int = 0
    /// The highlighted words, or the words a note is about.
    var quote: String = ""
    var note: String = ""
    var createdAt: Date = Date()
    /// Highlight colour (see `HighlightColor`).
    var colorRaw: String = HighlightColor.yellow.rawValue

    var color: HighlightColor { HighlightColor(rawValue: colorRaw) ?? .yellow }

    enum Kind: String, CaseIterable {
        case highlight, note, liked, saved, word

        var label: String {
            switch self {
            case .highlight: "Highlights"
            case .note: "Notes"
            case .liked: "Liked"
            case .saved: "Bookmarks"
            case .word: "Words"
            }
        }

        var one: String {
            switch self {
            case .highlight: "Highlight"
            case .note: "Note"
            case .liked: "Liked"
            case .saved: "Bookmark"
            case .word: "Word"
            }
        }

        var you: String {
            switch self {
            case .highlight: "You highlighted"
            case .note: "You noted"
            case .liked: "You liked"
            case .saved: "You bookmarked"
            case .word: "You saved a word"
            }
        }
    }

    var kind: Kind {
        get { Kind(rawValue: kindRaw) ?? .liked }
        set { kindRaw = newValue.rawValue }
    }

    init(kind: Kind, book: Book, index: Int, passage: Passage) {
        self.kindRaw = kind.rawValue
        self.bookID = book.id
        self.bookTitle = book.title
        self.chapter = passage.chapter
        self.index = index
        self.passage = passage.text
    }

    /// The words to show on a card.
    var excerpt: String {
        switch kind {
        case .highlight: quote
        case .note: note
        case .liked, .saved: passage
        case .word: "\(quote) — \(note)"
        }
    }

    var meta: String {
        [bookTitle, chapter, createdAt.formatted(.dateTime.month(.abbreviated).day())]
            .filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// The same line for the activity feed on Home, where "2 hours ago" reads better than a
    /// date and the chapter is dropped to keep it to one line.
    var feedMeta: String {
        [bookTitle, createdAt.formatted(.relative(presentation: .named))]
            .filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

/// Highlight colours. Drawn as a soft wash behind the words, so the text keeps full contrast
/// on every background.
enum HighlightColor: String, CaseIterable, Identifiable {
    case yellow, green, blue, pink, purple
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
    var hex: UInt32 {
        switch self {
        case .yellow: 0xF5C542
        case .green: 0x52C77A
        case .blue: 0x5B9DF5
        case .pink: 0xF07AA8
        case .purple: 0xA58BF5
        }
    }
    static var last: HighlightColor {
        get { HighlightColor(rawValue: UserDefaults.standard.string(forKey: "highlightColor") ?? "") ?? .yellow }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "highlightColor") }
    }
}
