import Observation
import SwiftData
import SwiftUI
import UIKit
import WidgetKit

enum Route: Hashable { case home, library, saved, reader, account }

struct NoteDraft: Identifiable {
    let id = UUID()
    let bookID: String
    let index: Int
    let quote: String
    var editing: Keepsake?
}

enum Haptics {
    static func tap() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func firm() { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
}

/// App state and everything that changes your books and saved items.
@MainActor @Observable
final class AppModel {
    let context: ModelContext
    let listener = Listener()
    let log = ReadingLog()

    var route: Route = .home
    var searching = false
    var query = ""
    var noteDraft: NoteDraft?
    /// A saved item being turned into a picture or text to send.
    var shareItem: Keepsake?
    var showPaste = false
    /// Kept for the welcome screens. Home is the first page, so this stays off unless asked.
    var showOnboarding = false

    func finishOnboarding() {
        UserDefaults.standard.set(true, forKey: "seenOnboarding")
        showOnboarding = false
    }

    /// "Your reading": goal, streaks and the year's recap.
    var showProgress = false
    /// Selected words being explained by Apple Intelligence.
    var explain: ExplainRequest?
    /// Opens the Files picker. Presented straight from UIKit: hosting it in SwiftUI let screen
    /// updates behind it break the picker's search field.
    var showImporter = false {
        didSet { if showImporter && !oldValue { presentPicker() } }
    }
    private let picker = PickerDelegate()

    private func presentPicker() {
        // Same setup as apps whose picker search works: any file (Readable explains if one
        // can't be read), opened in place. Readable copies and downloads each file itself, so
        // books still in iCloud come through. A list of specific types made iOS 27's picker
        // crash when you tapped Search; asking the picker to copy made batches fail.
        let vc = UIDocumentPickerViewController(forOpeningContentTypes: [.item], asCopy: false)
        vc.allowsMultipleSelection = true
        vc.delegate = picker
        picker.done = { [weak self] urls in
            self?.showImporter = false
            if !urls.isEmpty { self?.importFiles(urls) }
        }
        var top = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first?.rootViewController
        while let next = top?.presentedViewController { top = next }
        guard let top else { showImporter = false; return }
        top.present(vc, animated: true)
    }
    var showStyle = false
    var showContents = false
    /// Choosing several books in the library, to remove them together.
    var selecting = false
    var selection = Set<String>()
    var importing = false
    /// Books added so far out of how many were picked.
    var importProgress = (done: 0, total: 0)
    var toast: String?
    var alert: String?

    private(set) var currentBookID: String? {
        didSet { UserDefaults.standard.set(currentBookID, forKey: "currentBookID") }
    }
    private var passageCache: [String: [Passage]] = [:]
    private var toastTask: Task<Void, Never>?

    init(context: ModelContext) {
        self.context = context
        currentBookID = UserDefaults.standard.string(forKey: "currentBookID")
        listener.passages = { [unowned self] id in passages(for: id) }
        listener.titleFor = { [unowned self] id in book(id)?.title ?? "Readable" }
        listener.onAdvance = { [unowned self] id, index in
            book(id)?.position = index
            noteActivity(book(id))
        }
        listener.onFallback = { [unowned self] voice in say("\(voice) didn’t load, so your iPhone’s voice is reading this part") }
        startClock()
        refreshWidgets()
    }

    // MARK: Reading time

    /// The last time you turned a page or the reader moved on by itself.
    private var lastActivity = Date.distantPast
    private static let tick = 15

    /// Call when a page turns. Also marks a book finished when you reach the end.
    func noteActivity(_ book: Book?) {
        lastActivity = .now
        if let book, book.status == .finished, book.finishedAt == nil { book.finishedAt = .now }
    }

    /// Counts reading time while a book is open (and pages are turning) or being read aloud.
    private func startClock() {
        Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Self.tick))
                self?.countTick()
            }
        }
    }

    private func countTick() {
        let active = UIApplication.shared.applicationState == .active
        let reading = active && route == .reader && Date.now.timeIntervalSince(lastActivity) < 300
        let listening = listener.status == .playing || listener.status == .loading
        guard reading || listening else { return }
        let id = listening ? listener.bookID : currentBookID
        let wasRead = log.didRead(on: .now)
        let minutes = log.todayMinutes
        let reachedGoal = log.add(Self.tick, book: id)
        if reachedGoal { Haptics.success(); say("You reached today’s goal") }
        if log.todayMinutes != minutes {
            // The widgets redraw when the streak or goal changes; otherwise they pick up the
            // new minutes on their own schedule.
            refreshWidgets(reload: reachedGoal || log.didRead(on: .now) != wasRead)
        }
    }

    /// Hands your highlights, notes and streak to the home-screen widgets.
    func refreshWidgets(reload: Bool = true) {
        let kinds = [Keepsake.Kind.highlight.rawValue, Keepsake.Kind.note.rawValue]
        var fetch = FetchDescriptor<Keepsake>(predicate: #Predicate { kinds.contains($0.kindRaw) },
                                              sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        fetch.fetchLimit = 120
        let kept = (try? context.fetch(fetch)) ?? []
        let items = kept.compactMap { k -> WidgetData.Item? in
            let q = k.shareQuote.trimmingCharacters(in: .whitespacesAndNewlines)
            guard q.count >= 12 else { return nil }
            return WidgetData.Item(id: k.id, quote: String(q.prefix(400)), source: k.source)
        }
        WidgetData(items: items, streak: log.streak, todayMinutes: log.todayMinutes, goal: log.goal,
                   readToday: log.didRead(on: .now), day: ReadingLog.key(.now)).save()
        if reload { WidgetCenter.shared.reloadAllTimelines() }
    }

    /// Links from the widgets: readable://keepsake/<id>
    func handleLink(_ url: URL) {
        guard url.scheme == "readable" else { return }
        if url.host == "keepsake", let id = url.pathComponents.last,
           let k = try? context.fetch(FetchDescriptor<Keepsake>(predicate: #Predicate { $0.id == id })).first {
            open(k)
        } else if url.host == "continue" {
            continueReading()
        }
    }

    // MARK: Navigation

    func go(_ route: Route) {
        if route == .reader && currentBook == nil { return }
        searching = false
        query = ""
        showStyle = false
        showContents = false
        selecting = false
        selection.removeAll()
        withAnimation(.snappy(duration: 0.25)) { self.route = route }
    }

    private var routeBeforeAccount: Route = .home

    func openAccount() {
        if route != .account { routeBeforeAccount = route }
        go(.account)
    }

    func closeAccount() { go(routeBeforeAccount) }

    func say(_ message: String) {
        toast = message
        toastTask?.cancel()
        toastTask = Task { try? await Task.sleep(for: .seconds(1.8)); if !Task.isCancelled { toast = nil } }
        UIAccessibility.post(notification: .announcement, argument: message)
    }

    // MARK: Books

    func book(_ id: String?) -> Book? {
        guard let id else { return nil }
        return try? context.fetch(FetchDescriptor<Book>(predicate: #Predicate { $0.id == id })).first
    }

    var currentBook: Book? { book(currentBookID) }

    var lastBook: Book? {
        currentBook ?? (try? context.fetch(FetchDescriptor<Book>(sortBy: [SortDescriptor(\.addedAt, order: .reverse)])))?.max { $0.lastTouched < $1.lastTouched }
    }

    func passages(for id: String) -> [Passage] {
        if let cached = passageCache[id] { return cached }
        guard let book = book(id) else { return [] }
        let p = TextProcessing.passages(from: book.text)
        passageCache[id] = p
        if book.passageCount != p.count { book.passageCount = p.count }
        return p
    }

    func open(_ book: Book, at index: Int? = nil) {
        if currentBookID != book.id, listener.bookID != book.id { listener.stop() }
        currentBookID = book.id
        if let index { book.position = index }
        book.openedAt = .now
        noteActivity(book)
        go(.reader)
    }

    /// The banner in the reader that explains highlights and notes, until you dismiss it or use them.
    private(set) var showKeepHint = !UserDefaults.standard.bool(forKey: "seenSelectHint")

    func dismissKeepHint() {
        guard showKeepHint else { return }
        UserDefaults.standard.set(true, forKey: "seenSelectHint")
        withAnimation(.snappy(duration: 0.25)) { showKeepHint = false }
    }

    func continueReading() {
        if let book = lastBook { open(book) } else { showImporter = true }
    }

    private var incoming: [URL] = []
    private var incomingTask: Task<Void, Never>?

    func receive(_ url: URL) {
        guard url.isFileURL else { handleLink(url); return }
        incoming.append(url)
        incomingTask?.cancel()
        incomingTask = Task {
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            let batch = incoming; incoming = []
            importFiles(batch)
        }
    }

    func importFiles(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        importing = true
        importProgress = (0, urls.count)
        Task {
            var added: [Book] = []
            var failures: [String] = []
            // First bring every picked file onto the phone, while the picker's permission is
            // fresh; then read them one by one.
            let copies: [(name: String, result: Result<URL, Error>)] = await Task.detached(priority: .userInitiated) {
                urls.map { url in (url.lastPathComponent, Result { try Importer.localCopy(url) }) }
            }.value
            for (name, result) in copies {
                do {
                    let local = try result.get()
                    let read = try await Task.detached(priority: .userInitiated) {
                        defer { try? FileManager.default.removeItem(at: local) }
                        return try Importer.read(local, name: name)
                    }.value
                    added.append(add(read))
                } catch {
                    failures.append(error is ImportError ? error.localizedDescription : "“\((name as NSString).deletingPathExtension)”: \(error.localizedDescription)")
                }
                importProgress.done += 1
            }
            importing = false
            if !failures.isEmpty && added.count > 0 {
                failures.insert("Added \(added.count) of \(urls.count). These couldn’t be read:", at: 0)
            }
            if added.count == 1, let book = added.first {
                Haptics.success(); say("Added to your library"); open(book)
            } else if added.count > 1 {
                // Several at once: stay in the library so you can see them all.
                Haptics.success(); go(.library); say("Added \(added.count) books")
            }
            if !failures.isEmpty { alert = failures.joined(separator: "\n\n") }
        }
    }

    func addPasted(title: String, text: String) {
        let (passages, start) = TextProcessing.layout(text)
        guard !passages.isEmpty else { alert = "There isn’t enough text there to make a passage yet."; return }
        let name = title.isEmpty ? String(text.split(separator: " ").prefix(6).joined(separator: " ")) : title
        let book = add(ImportedBook(title: Importer.prettyTitle(name), author: "", text: text, cover: nil, passages: passages, start: start))
        Haptics.success(); say("Added to your library"); open(book)
    }

    /// The "Free books" choice on an empty shelf. Nothing is added until this is chosen.
    func addFreeBooks() {
        let titles = Set(((try? context.fetch(FetchDescriptor<Book>())) ?? []).map(\.title))
        let missing = Starters.all.filter { !titles.contains($0.title) }
        guard !missing.isEmpty else { say("Those books are already in your library"); return }
        Starters.markDone()
        Task {
            // Added last to first, so the first one shows first on Home.
            for info in missing.reversed() {
                guard let read = await Task.detached(priority: .utility, operation: { Starters.read(info) }).value else { continue }
                _ = add(ImportedBook(title: read.title, author: read.author, text: read.text,
                                     cover: Starters.cover(info), passages: read.passages, start: read.start))
            }
        }
    }

    private func add(_ read: ImportedBook) -> Book {
        let book = Book(title: read.title, author: read.author, text: read.text, cover: read.cover, passageCount: read.passages.count)
        book.position = read.start
        context.insert(book)
        passageCache[book.id] = read.passages
        commit()
        return book
    }

    func remove(_ book: Book) {
        if listener.bookID == book.id { listener.stop() }
        if currentBookID == book.id { currentBookID = nil; if route == .reader { go(.home) } }
        passageCache[book.id] = nil
        context.delete(book)
        commit()
        say("Book removed")
    }

    func toggleSelected(_ book: Book) {
        if selection.contains(book.id) { selection.remove(book.id) } else { selection.insert(book.id) }
        Haptics.tap()
    }

    func removeSelected() {
        let ids = selection
        guard !ids.isEmpty else { return }
        if let id = listener.bookID, ids.contains(id) { listener.stop() }
        if let id = currentBookID, ids.contains(id) { currentBookID = nil }
        for id in ids { passageCache[id] = nil; if let b = book(id) { context.delete(b) } }
        commit()
        withAnimation(.snappy(duration: 0.25)) { selecting = false; selection.removeAll() }
        Haptics.success()
        say(ids.count == 1 ? "Book removed" : "\(ids.count) books removed")
    }

    func restart(_ book: Book) {
        book.position = 0
        listener.follow(book.id, 0)
    }

    // MARK: Keepsakes

    /// Bumped on every save, so views that look things up here (the reader's Like and
    /// Bookmark, highlights) redraw the moment something changes.
    private(set) var revision = 0

    private func commit() {
        try? context.save()
        revision += 1
        refreshWidgets()
    }

    private func keepsakes(_ kind: Keepsake.Kind, _ bookID: String, _ index: Int) -> [Keepsake] {
        _ = revision
        let raw = kind.rawValue
        return (try? context.fetch(FetchDescriptor<Keepsake>(predicate: #Predicate {
            $0.kindRaw == raw && $0.bookID == bookID && $0.index == index
        }))) ?? []
    }

    func isKept(_ kind: Keepsake.Kind, _ book: Book, _ index: Int) -> Bool {
        !keepsakes(kind, book.id, index).isEmpty
    }

    func highlights(_ book: Book, _ index: Int) -> [Keepsake] { keepsakes(.highlight, book.id, index) }

    func toggle(_ kind: Keepsake.Kind, _ book: Book, _ index: Int) {
        let existing = keepsakes(kind, book.id, index)
        if existing.isEmpty {
            let p = passages(for: book.id)
            guard p.indices.contains(index) else { return }
            context.insert(Keepsake(kind: kind, book: book, index: index, passage: p[index]))
            // The rail animates; VoiceOver users hear it instead.
            Haptics.firm()
            UIAccessibility.post(notification: .announcement, argument: kind == .liked ? "Liked" : "Bookmarked")
        } else {
            existing.forEach(context.delete)
            Haptics.tap()
        }
        commit()
    }

    /// Highlights merge with any they touch.
    func highlight(_ book: Book, _ index: Int, range: NSRange, color: HighlightColor = .last) {
        HighlightColor.last = color
        dismissKeepHint()
        let p = passages(for: book.id)
        guard p.indices.contains(index), range.length >= 2 else { return }
        let text = p[index].text as NSString
        let overlap = highlights(book, index).filter { $0.end >= range.location && $0.start <= NSMaxRange(range) }
        let start = ([range.location] + overlap.map(\.start)).min()!
        let end = min(text.length, ([NSMaxRange(range)] + overlap.map(\.end)).max()!)
        overlap.forEach(context.delete)
        let k = Keepsake(kind: .highlight, book: book, index: index, passage: p[index])
        k.start = start; k.end = end
        k.colorRaw = color.rawValue
        k.quote = text.substring(with: NSRange(location: start, length: end - start))
        context.insert(k)
        commit()
        Haptics.firm(); say("Highlighted")
    }

    /// Clears highlighting from the selected words, trimming or splitting highlights they touch.
    func unhighlight(_ book: Book, _ index: Int, range: NSRange) {
        let p = passages(for: book.id)
        guard p.indices.contains(index) else { return }
        let text = p[index].text as NSString
        let lo = range.location, hi = NSMaxRange(range)
        for h in highlights(book, index) where h.end > lo && h.start < hi {
            let pieces = [(h.start, min(h.end, lo)), (max(h.start, hi), h.end)].filter { $0.1 - $0.0 >= 2 }
            for (a, b) in pieces {
                let k = Keepsake(kind: .highlight, book: book, index: index, passage: p[index])
                k.start = a; k.end = b; k.colorRaw = h.colorRaw
                k.quote = text.substring(with: NSRange(location: a, length: b - a))
                context.insert(k)
            }
            context.delete(h)
        }
        commit()
        Haptics.tap(); say("Highlight removed")
    }

    func startNote(_ book: Book, _ index: Int, quote: String) {
        noteDraft = NoteDraft(bookID: book.id, index: index, quote: quote)
    }

    func saveNote(_ draft: NoteDraft, body: String) {
        dismissKeepHint()
        let body = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty else { return }
        if let k = draft.editing {
            k.note = body
        } else if let book = book(draft.bookID) {
            let p = passages(for: book.id)
            guard p.indices.contains(draft.index) else { return }
            let k = Keepsake(kind: .note, book: book, index: draft.index, passage: p[draft.index])
            k.quote = draft.quote; k.note = body
            context.insert(k)
        }
        commit()
        Haptics.success(); say(draft.editing == nil ? "Note saved" : "Note updated")
    }

    // MARK: Words

    /// A word already kept from this book, if any.
    func savedWord(_ request: ExplainRequest) -> Keepsake? {
        _ = revision
        let raw = Keepsake.Kind.word.rawValue, id = request.bookID, term = request.term.lowercased()
        let found = (try? context.fetch(FetchDescriptor<Keepsake>(predicate: #Predicate { $0.kindRaw == raw && $0.bookID == id }))) ?? []
        return found.first { $0.quote.lowercased() == term }
    }

    /// Keeps an explained word and its meaning in Saved → Words, or takes it out again.
    func toggleWord(_ request: ExplainRequest, meaning: String) {
        if let existing = savedWord(request) {
            context.delete(existing); commit()
            Haptics.tap(); say("Removed from Words")
            return
        }
        guard let book = book(request.bookID) else { return }
        let p = passages(for: book.id)
        guard p.indices.contains(request.index) else { return }
        let k = Keepsake(kind: .word, book: book, index: request.index, passage: p[request.index])
        k.quote = request.term
        k.note = meaning.trimmingCharacters(in: .whitespacesAndNewlines)
        context.insert(k)
        commit()
        Haptics.success(); say("Saved to Words")
    }

    func remove(_ keepsake: Keepsake) {
        context.delete(keepsake)
        commit()
        say("Removed")
    }

    /// "Erase all data": wipes books, saved items and settings so the app opens like a first install.
    func startOver(style: Style, account: Account) {
        listener.stop()
        try? context.delete(model: Keepsake.self)
        try? context.delete(model: Book.self)
        commit()
        passageCache.removeAll()
        currentBookID = nil
        account.signOut()
        log.reset()
        style.size = 24; style.font = .sans; style.bold = true; style.spacing = .normal
        style.followsSystem = true
        style.theme = Style.theme(for: UIScreen.main.traitCollection.userInterfaceStyle)
        // Last, so the settings saved by the lines above are cleared too.
        UserDefaults.standard.removePersistentDomain(forName: Bundle.main.bundleIdentifier ?? "")
        showKeepHint = true
        showOnboarding = false
        go(.home)
    }

    func open(_ keepsake: Keepsake) {
        guard let book = book(keepsake.bookID) else { say("That book is no longer on this phone"); return }
        open(book, at: keepsake.index)
    }
}

/// Hands picked files back to the app.
final class PickerDelegate: NSObject, UIDocumentPickerDelegate {
    var done: (([URL]) -> Void)?
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        done?(urls)
    }
    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        done?([])
    }
}
