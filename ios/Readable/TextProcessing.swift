import Foundation

struct Passage: Hashable {
    let text: String
    let chapter: String
}

/// Ported from the web reader (reader.js): skip front matter, then cut the book into
/// one-idea passages. Kept behaviour-for-behaviour so a book splits the same way on both.
enum TextProcessing {

    // MARK: Regex helpers (NSString / UTF-16 offsets, like JavaScript strings)

    private static var cache: [String: NSRegularExpression] = [:]
    private static let lock = NSLock()

    static func re(_ pattern: String, _ options: NSRegularExpression.Options = []) -> NSRegularExpression {
        let key = "\(options.rawValue)|\(pattern)"
        lock.lock(); defer { lock.unlock() }
        if let r = cache[key] { return r }
        let r = try! NSRegularExpression(pattern: pattern, options: options)
        cache[key] = r
        return r
    }

    static func test(_ r: NSRegularExpression, _ s: String) -> Bool {
        r.firstMatch(in: s, range: NSRange(location: 0, length: (s as NSString).length)) != nil
    }

    static func count(_ r: NSRegularExpression, _ s: String) -> Int {
        r.numberOfMatches(in: s, range: NSRange(location: 0, length: (s as NSString).length))
    }

    static func replace(_ r: NSRegularExpression, _ s: String, with t: String) -> String {
        r.stringByReplacingMatches(in: s, range: NSRange(location: 0, length: (s as NSString).length), withTemplate: t)
    }

    static func trim(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }
    static func len(_ s: String) -> Int { (s as NSString).length }

    // MARK: Start at the Introduction or Chapter 1

    private static let smallWords = re("^(of|the|and|to|a|an|in|for|on|with|is|by|as|at|or|from|into|your|you)$")
    private static let capitalised = re("^[^a-z]*[A-Z0-9]")

    /// Mostly capitalised words, not counting the small ones a title leaves lower case.
    static func titleLike(_ s: String) -> Bool {
        let words = trim(s).split(whereSeparator: { $0.isWhitespace }).map(String.init)
            .filter { !$0.isEmpty && !test(smallWords, $0) }
        guard !words.isEmpty else { return false }
        return Double(words.filter { test(capitalised, $0) }.count) / Double(words.count) >= 0.6
    }

    static func fromChapterOne(_ text: String) -> String {
        let s = text as NSString
        let n = s.length
        let head = re("(I ?N ?T ?R ?O ?D ?U ?C ?T ?I ?O ?N|Introduction|CHAPTER\\s+(?:1|ONE|I)|Chapter\\s+(?:1|One|I))(?![a-z0-9])")
        let entry = re("\\b(?:chapter|section|part|secret\\s*#)|\\s\\d{1,3}\\s+(?=[A-Z])|(?:^|\\s)\\d{1,2}\\s?[.|]\\s?[A-Z]|\\b[xvi]{1,5}\\s*$",
                       [.caseInsensitive, .anchorsMatchLines])
        let limit = Double(n) * 0.4

        func slice(_ a: Int, _ b: Int? = nil) -> String {
            let lo = max(0, min(a, n)), hi = max(lo, min(b ?? n, n))
            return s.substring(with: NSRange(location: lo, length: hi - lo))
        }
        func lineStart(_ at: Int) -> Int {
            guard at > 0 else { return 0 }
            let r = s.range(of: "\n", options: .backwards, range: NSRange(location: 0, length: min(at, n)))
            return r.location == NSNotFound ? 0 : r.location + 1
        }
        func lineEnd(_ at: Int) -> Int {
            guard at < n else { return n }
            let r = s.range(of: "\n", range: NSRange(location: max(0, at), length: n - max(0, at)))
            return r.location == NSNotFound ? n : r.location
        }
        // A heading starts a line, or follows a page number, a sentence end, or repeats of itself.
        func standsAlone(_ at: Int, _ length: Int) -> Bool {
            let before = slice(lineStart(at), at)
            let title = len(trim(before)) < 120 && titleLike(replace(re("[=*_~#-]{3,}"), before, with: " "))
            if !trim(before).isEmpty && !title
                && !test(re("(?:^|\\s)(?:-?\\d{1,3}-?|[xvi]{1,6})\\s*$|[.!?:”\"’)]\\s*$|(introduction|chapter)\\s*$", .caseInsensitive), before) {
                return false
            }
            let after = slice(at + length, at + length + 3)
            return !test(re("^\\s*[a-z,;(]"), after) || test(re("^\\s*\\n"), after)
        }
        // "Introduction 10" / "Introduction xiii": a running header, so the section began earlier.
        func runningHeader(_ at: Int, _ length: Int) -> Bool {
            test(re("^\\s*(?:\\d{1,3}|[xvi]{1,6})\\s*(?:\\n|$|[A-Z]?[a-z])"), slice(at + length, at + length + 12))
                && !test(re("^\\s*\\d{1,3}\\s*\\n\\s*(?:chapter|[A-Z][A-Z ]{3,})", .caseInsensitive), slice(at + length, at + length + 40))
        }
        func entries(_ from: Int, _ to: Int) -> Int { count(entry, slice(from, to)) }
        func contentsLine(_ raw: String) -> Bool {
            let line = trim(raw)
            if line.isEmpty { return true }
            let l = len(line)
            if l > 120 {
                return Double(count(entry, line)) >= max(3, Double(l) / 120)
                    && Double(count(re("[a-z][.!?]\\s"), line)) < Double(l) / 400
            }
            return test(re("\\d\\s*$"), line)
                || test(re("^(\\d|chapter|section|part|secret|contents)", .caseInsensitive), line)
                || titleLike(line)
        }
        // A contents page lists several entries close together... or, as lines, a run of short titles.
        func looksLikeContents(_ at: Int) -> Bool {
            if entries(at, at + 300) >= 3 { return true }
            if lineEnd(at) - at > 300 && !test(re("[a-z][.!?]\\s"), slice(at, at + 200))
                && titleLike(replace(re("\\b\\w\\b"), slice(at, at + 200), with: "")) { return true }
            let lines = slice(lineEnd(at) + 1, lineEnd(at) + 400).components(separatedBy: "\n")
                .filter { !trim($0).isEmpty }.prefix(4)
            return lines.isEmpty || (lines.count == 4 && lines.allSatisfy { len(trim($0)) < 70 && contentsLine($0) })
        }
        func contentsEnd(_ at: Int) -> Int {
            var end = lineEnd(at)
            while end < n {
                let next = lineEnd(end + 1)
                // One subtitle in sentence case ("Get to know the Holy Spirit") does not end the contents.
                let following = slice(next + 1, lineEnd(next + 1))
                if !contentsLine(slice(end + 1, next))
                    && !(next - end < 70 && contentsLine(following) && !trim(following).isEmpty) { break }
                end = next
            }
            return end + 1
        }

        var afterContents = -1, firstEntry = false
        var searchFrom = 0
        while searchFrom < n,
              let m = head.firstMatch(in: text, range: NSRange(location: searchFrom, length: n - searchFrom)),
              Double(m.range.location) < limit {
            let at = m.range.location, length = m.range.length
            searchFrom = at + max(length, 1)
            if !standsAlone(at, length) { continue }
            if looksLikeContents(at) {
                if afterContents < 0 {
                    let near = slice(max(0, at - 80), at)
                    let contentsWord = test(re("contents[^a-z]*$", .caseInsensitive), near)
                    firstEntry = contentsWord || !test(re("contents", .caseInsensitive), slice(max(0, at - 400), at))
                }
                afterContents = contentsEnd(at)
                searchFrom = max(searchFrom, afterContents)
                continue
            }
            if runningHeader(at, length) {
                // The section was already under way: it began where the contents ended.
                if afterContents >= 0 && firstEntry { return slice(afterContents) }
                continue
            }
            // The contents named this section first and only a page or two sits between: start there.
            let start: Int
            if afterContents >= 0 && firstEntry && at - afterContents < 3000
                && test(re("[a-z]{3,}[.!?,]"), slice(afterContents, at)) {
                start = afterContents
            } else {
                start = lineStart(at) == at || trim(slice(lineStart(at), at)).isEmpty ? lineStart(at) : at
            }
            return slice(start)
        }
        return afterContents > 0 ? slice(afterContents) : text
    }

    // MARK: Passages

    static func chunkify(_ text: String) -> [Passage] {
        var out: [Passage] = []
        var chapter = ""
        var buf = ""
        func flush() {
            let t = trim(buf)
            if len(t) > 20 { out.append(Passage(text: t, chapter: chapter)) }
            buf = ""
        }
        let lines = text.components(separatedBy: "\n")
        let headingEnd = re("[.!?,;:]$")
        let startsCapital = re("^[^a-z]*[A-Z“\"‘']")
        let rule = re("^[=\\-*_~#\\s]{3,}$")
        let markdownHeading = re("^#{1,3}\\s+(.*)")
        let capsEnd = re("[.!?,;:”\"]$")
        let hasCapital = re("[A-Z]")
        let sentenceSplit = re("(?<=[.!?…”\"])\\s+")
        let lineEndsThought = re("[.!?…”\"’:)]$")
        let wordStart = re("\\b(\\w)(\\w*)")
        // "Chapter 3", "PART TWO: Rest", "Introduction". Capitalised, so a wrapped line that
        // happens to begin "part of the…" is not taken for one.
        let numbers = "[0-9]+|[ivxlc]+|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|thirteen|fourteen|fifteen|sixteen|seventeen|eighteen|nineteen|twenty"
        let chapterLine = re("^(?:(?:chapter|part|section|book)\\s+(?:\(numbers))\\b.*|(?:introduction|prologue|epilogue|foreword|preface|conclusion|afterword|appendix|acknowledg\\w*|contents)(?:\\s*[:\\-–—].*)?)$",
                             .caseInsensitive)
        let numberOnly = re("^(chapter|part|section|book)\\s+(\(numbers))[.:]?$", .caseInsensitive)
        let titleLine = re("^[A-Z“\"‘'][^0-9]*[A-Za-z]{3}")
        var skip = Set<Int>()

        let leadingNumber = re("^(chapter|part|section|book)\\s+(\(numbers))[.:]?\\s*", .caseInsensitive)
        let inlineChapter = re("^(?:CHAPTER|Chapter|PART|Part)\\s+(?:\(numbers))\\b", .caseInsensitive)
        let small: Set<String> = ["a", "an", "and", "as", "at", "but", "by", "for", "in", "of", "on", "or", "the", "to", "with", "from", "into", "your", "you", "is"]

        /// "PART 3 THE BEATITUDES" → "Part 3 · The Beatitudes"
        func pretty(_ raw: String) -> String {
            let line = raw.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            let ns = line as NSString
            guard let m = leadingNumber.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) else { return titleCase(line) }
            let word = ns.substring(with: m.range(at: 1)).lowercased().capitalized
            let number = ns.substring(with: m.range(at: 2))
            let roman = number.range(of: "^[ivxlc]+$", options: [.regularExpression, .caseInsensitive]) != nil
            let num = Int(number) != nil ? number : roman ? number.uppercased() : number.lowercased().capitalized
            let rest = ns.substring(from: m.range.location + m.range.length).trimmingCharacters(in: .whitespaces)
            return rest.isEmpty ? "\(word) \(num)" : "\(word) \(num) · \(titleCase(rest))"
        }

        /// "CHAPTER 17 The First and Second Beatitudes Becoming a child is…" run together on one
        /// line (common in PDFs): split off the heading, keep the rest as text.
        func splitInline(_ line: String) -> (String, String)? {
            let ns = line as NSString
            guard len(line) > 70, line.first?.isUppercase == true,
                  let m = inlineChapter.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) else { return nil }
            let words = ns.substring(from: m.range.location + m.range.length).split(separator: " ").map(String.init)
            var title: [String] = []
            for w in words {
                let bare = w.trimmingCharacters(in: .punctuationCharacters)
                if bare.first?.isUppercase == true || small.contains(bare.lowercased()) { title.append(w) } else { break }
                if title.count > 12 { return nil }
            }
            // The capitalised word just before the lowercase run starts the first sentence.
            while let last = title.last, small.contains(last.lowercased()) { title.removeLast() }
            if title.count > 1 { title.removeLast() }
            while let last = title.last, small.contains(last.lowercased()) { title.removeLast() }
            let heading = ns.substring(with: m.range) + (title.isEmpty ? "" : " " + title.joined(separator: " "))
            let body = (line as NSString).substring(from: min(ns.length, (heading as NSString).length)).trimmingCharacters(in: .whitespaces)
            return (pretty(heading), body)
        }

        func titleCase(_ line: String) -> String {
            guard line == line.uppercased() else { return line }
            let ns = line as NSString
            var titled = "", last = 0
            for m in wordStart.matches(in: line, range: NSRange(location: 0, length: ns.length)) {
                titled += ns.substring(with: NSRange(location: last, length: m.range.location - last))
                titled += ns.substring(with: m.range(at: 1)) + ns.substring(with: m.range(at: 2)).lowercased()
                last = m.range.location + m.range.length
            }
            return titled + ns.substring(from: last)
        }

        // A short title-case line followed by a capitalised one is a heading, not a wrapped sentence.
        func isHeading(_ line: String, _ i: Int) -> Bool {
            guard len(line) < 60, !test(headingEnd, line) else { return false }
            let words = line.split(whereSeparator: { $0.isWhitespace })
            guard !words.isEmpty else { return false }
            guard Double(words.filter { test(capitalised, String($0)) }.count) / Double(words.count) >= 0.6 else { return false }
            var next = "A"
            var j = i + 1
            while j < lines.count { let t = trim(lines[j]); if !t.isEmpty { next = t; break }; j += 1 }
            return test(startsCapital, next)
        }

        for (index, raw) in lines.enumerated() {
            var line = trim(raw)
            if line.isEmpty || skip.contains(index) { continue }
            let mns = line as NSString
            if let h = markdownHeading.firstMatch(in: line, range: NSRange(location: 0, length: mns.length)) {
                flush(); chapter = pretty(mns.substring(with: h.range(at: 1))); continue
            }
            if let (heading, body) = splitInline(line) { flush(); chapter = heading; line = body; if line.isEmpty { continue } }
            // "Chapter 3", "Introduction", "Part Two": a new chapter. A bare "Chapter 3" takes
            // the title on the line after it: "Chapter 3 · The Quiet Hour".
            if len(line) <= 70 && line.first?.isUppercase == true && test(chapterLine, line) && !test(headingEnd, line) {
                flush()
                var name = pretty(line)
                if test(numberOnly, line) {
                    var j = index + 1
                    while j < lines.count && trim(lines[j]).isEmpty { j += 1 }
                    if j < lines.count {
                        let next = trim(lines[j])
                        if len(next) < 60 && test(titleLine, next) && !test(headingEnd, next) && !test(chapterLine, next) {
                            name += " · " + titleCase(next); skip.insert(j)
                        }
                    }
                }
                chapter = name
                continue
            }
            if isHeading(line, index) { flush(); buf = line; flush(); continue }
            if test(rule, line) { continue }
            let ns = line as NSString
            if len(line) <= 70 && line.filter(\.isLetter).count >= 4 && !test(capsEnd, line) && line == line.uppercased() && test(hasCapital, line) {
                flush()
                var titled = ""
                var last = 0
                for m in wordStart.matches(in: line, range: NSRange(location: 0, length: ns.length)) {
                    titled += ns.substring(with: NSRange(location: last, length: m.range.location - last))
                    titled += ns.substring(with: m.range(at: 1)) + ns.substring(with: m.range(at: 2)).lowercased()
                    last = m.range.location + m.range.length
                }
                chapter = titled + ns.substring(from: last)
                continue
            }
            var sentences: [String] = []
            var last = 0
            for m in sentenceSplit.matches(in: line, range: NSRange(location: 0, length: ns.length)) {
                sentences.append(ns.substring(with: NSRange(location: last, length: m.range.location - last)))
                last = m.range.location + m.range.length
            }
            sentences.append(ns.substring(from: last))
            for sentence in sentences {
                if !buf.isEmpty && len(buf + " " + sentence) > 420 { flush() }
                buf += (buf.isEmpty ? "" : " ") + sentence
                if len(buf) >= 200 { flush() }
            }
            // A line cut off mid-sentence (hard-wrapped text, PDFs) carries on into the next one.
            if test(lineEndsThought, line) || len(buf) > 420 { flush() }
        }
        flush()
        return out
    }

    /// The book from its Introduction, or Chapter One if it has none. Copyright pages,
    /// dedications and the printed contents list are left out.
    static func layout(_ raw: String) -> (passages: [Passage], start: Int) {
        let main = fromChapterOne(raw)
        let opening = main.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "^#\\s*", with: "", options: .regularExpression)
        let label = opening.range(of: "^I ?N ?T ?R ?O ?D ?U ?C ?T ?I ?O ?N", options: [.regularExpression, .caseInsensitive]) != nil
            ? "Introduction" : "Beginning"
        var body = chunkify(main)
        for i in body.indices {
            if !body[i].chapter.isEmpty { break }
            body[i] = Passage(text: body[i].text, chapter: label)
        }
        return (body, 0)
    }

    static func passages(from raw: String) -> [Passage] { layout(raw).passages }
}
