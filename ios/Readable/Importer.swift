import PDFKit
import UIKit
import UniformTypeIdentifiers

enum ImportError: LocalizedError {
    case unsupported(String), empty(String)

    var errorDescription: String? {
        switch self {
        case .unsupported(let name): "Readable can’t open “\(name)”. Try a PDF or a text file."
        case .empty(let name): "No readable text was found in “\(name)”. Scanned PDFs need text recognition first."
        }
    }
}

struct ImportedBook {
    let title: String
    let author: String
    let text: String
    let cover: Data?
    let passages: [Passage]
    var start = 0
}

enum Importer {
    /// What the Files picker offers. Only types iOS itself knows: an unknown ("dynamic") type,
    /// like a guess for .md, breaks the picker's search when you tap Search on the keyboard.
    /// Markdown files are plain text, so they still show.
    static let types: [UTType] = [.pdf, .plainText, .rtf, .html, UTType("net.daringfireball.markdown")]
        .compactMap { $0 }
        .filter { !$0.isDynamic }

    /// Reads a file into text, a cover and passages. Runs off the main thread.
    static func read(_ url: URL, name original: String? = nil) throws -> ImportedBook {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let name = original ?? url.lastPathComponent
        let ext = url.pathExtension.lowercased()
        var text = "", author = ""
        var cover: Data?

        if ext == "pdf" {
            guard let pdf = PDFDocument(url: url) else { throw ImportError.unsupported(name) }
            author = (pdf.documentAttributes?[PDFDocumentAttribute.authorAttribute] as? String ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if let first = pdf.page(at: 0) {
                cover = first.thumbnail(of: CGSize(width: 360, height: 480), for: .mediaBox).jpegData(compressionQuality: 0.8)
            }
            // The PDF's own bookmarks are its real contents: mark each where its page begins.
            var marks: [Int: [String]] = [:]
            func collect(_ item: PDFOutline?, depth: Int) {
                guard let item, depth <= 4 else { return }
                for i in 0..<item.numberOfChildren {
                    guard let child = item.child(at: i) else { continue }
                    if let label = child.label?.trimmingCharacters(in: .whitespacesAndNewlines), !label.isEmpty,
                       let page = child.destination?.page { marks[pdf.index(for: page), default: []].append(label) }
                    collect(child, depth: depth + 1)
                }
            }
            collect(pdf.outlineRoot, depth: 1)
            var pages: [String] = []
            for i in 0..<pdf.pageCount {
                // Keep line breaks: they are how headings are found. Tidy the spaces within lines.
                let page = (pdf.page(at: i)?.string ?? "")
                    .components(separatedBy: .newlines)
                    .map { $0.replacingOccurrences(of: "[ \\t]+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces) }
                    .joined(separator: "\n")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                let headings = (marks[i] ?? []).map { "# \($0)\n" }.joined()
                if !page.isEmpty || !headings.isEmpty { pages.append(headings + page) }
            }
            text = pages.joined(separator: "\n\n")
        } else if ["rtf", "html", "htm"].contains(ext) {
            guard let attributed = try? NSAttributedString(url: url, options: [:], documentAttributes: nil) else { throw ImportError.unsupported(name) }
            text = attributed.string
        } else if !["txt", "text", "md", "markdown", ""].contains(ext) {
            throw ImportError.unsupported(name)
        } else {
            var encoding = String.Encoding.utf8
            if let s = try? String(contentsOf: url, usedEncoding: &encoding) { text = s }
            else if let s = try? String(contentsOf: url, encoding: .windowsCP1252) { text = s }
            else { throw ImportError.unsupported(name) }
        }

        text = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        let (passages, start) = TextProcessing.layout(text)
        guard !passages.isEmpty else { throw ImportError.empty(name) }
        return ImportedBook(title: prettyTitle((name as NSString).deletingPathExtension), author: author.count < 60 ? author : "",
                            text: text, cover: cover, passages: passages, start: start)
    }

    /// Copies a picked file into the app's own temporary folder. A file that lives in iCloud
    /// Drive (or another app) is downloaded first, so it can't go missing halfway through a batch.
    static func localCopy(_ url: URL) throws -> URL {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("imports", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let dest = dir.appendingPathComponent(UUID().uuidString).appendingPathExtension(url.pathExtension)
        var coordinationError: NSError?
        var copyError: Error?
        NSFileCoordinator().coordinate(readingItemAt: url, options: .withoutChanges, error: &coordinationError) { readable in
            do { try FileManager.default.copyItem(at: readable, to: dest) } catch { copyError = error }
        }
        if let error = coordinationError ?? copyError as NSError? { throw error }
        return dest
    }

    /// "play-like-a-man-win-like-a-woman" → "Play Like a Man Win Like a Woman"
    static func prettyTitle(_ raw: String) -> String {
        var t = raw.replacingOccurrences(of: "_", with: " ").trimmingCharacters(in: .whitespaces)
        if !t.contains(" ") && t.contains("-") { t = t.replacingOccurrences(of: "-", with: " ") }
        if t == t.lowercased() {
            let small: Set<String> = ["a", "an", "the", "of", "and", "to", "in", "for", "on", "with"]
            t = t.split(separator: " ").enumerated().map { i, w in
                let s = String(w)
                return i > 0 && small.contains(s) ? s : s.prefix(1).uppercased() + s.dropFirst()
            }.joined(separator: " ")
        }
        return t.isEmpty ? "Untitled" : t
    }
}
