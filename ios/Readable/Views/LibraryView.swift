import SwiftData
import SwiftUI

struct LibraryView: View {
    @Environment(AppModel.self) private var model
    @Environment(Style.self) private var style
    @Query private var books: [Book]
    @AppStorage("libraryGrid") private var grid = true
    @State private var filter: Book.Status?
    @State private var byTitle = false

    var body: some View {
        VStack(spacing: 0) {
            // Tags scroll sideways; sort and layout stay pinned on the right.
            HStack(spacing: 8) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        Chip(title: "All", count: books.count, selected: filter == nil) { filter = nil }
                        ForEach(Book.Status.allCases, id: \.self) { s in
                            Chip(title: s.label, count: books.filter { $0.status == s }.count, dot: s.dot, selected: filter == s) { filter = s }
                        }
                    }
                    .padding(.leading, 16)
                }
                SquareButton(icon: .sort, label: byTitle ? "Sort: by title" : "Sort: most recent") {
                    byTitle.toggle(); model.say(byTitle ? "Sorted by title" : "Sorted by most recent")
                }
                SquareButton(icon: grid ? .list : .grid, label: grid ? "Show as list" : "Show as grid") { grid.toggle() }
                    .padding(.trailing, 16)
            }
            .padding(.top, 8)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if !model.searching {
                        uploadCard
                        Button { model.showPaste = true } label: {
                            HStack(spacing: 8) { Icon(.clip, .md); Text("Paste text") }
                                .font(.subheadline).foregroundStyle(style.p.muted)
                                .padding(.leading, 12).padding(.trailing, 14).frame(minHeight: 44)
                                .background(style.p.surface2, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(style.p.line))
                        }
                        .buttonStyle(.press)
                        .padding(.top, 12)
                    }
                    HStack {
                        Text(model.searching ? "Results" : "Your uploads")
                            .font(.title3.weight(.semibold)).foregroundStyle(style.p.ink)
                            .accessibilityAddTraits(.isHeader)
                        Spacer()
                        if !books.isEmpty {
                            Button {
                                withAnimation(.snappy(duration: 0.25)) {
                                    if model.selecting { model.selecting = false; model.selection.removeAll() }
                                    else { model.selecting = true }
                                }
                            } label: {
                                Text(model.selecting ? "Cancel" : "Select").font(.body.weight(.medium)).foregroundStyle(style.p.ink)
                                    .frame(minHeight: 44).contentShape(Rectangle())
                            }
                            .buttonStyle(.press)
                        }
                    }
                    .padding(.top, model.searching ? 8 : 32).padding(.bottom, 4)
                    shelf
                }
                .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 120)
            }
            .scrollIndicators(.hidden)
        }
    }

    private var shown: [Book] {
        let q = model.query.trimmingCharacters(in: .whitespaces).lowercased()
        let list = books.filter { (filter == nil || $0.status == filter) && (q.isEmpty || ($0.title + " " + $0.author).lowercased().contains(q)) }
        return byTitle ? list.sorted { $0.title.localizedCompare($1.title) == .orderedAscending } : list.sorted { $0.lastTouched > $1.lastTouched }
    }

    private var uploadCard: some View {
        Button { model.showImporter = true } label: {
            HStack(spacing: 16) {
                ZStack {
                    if model.importing { ProgressView() } else { Icon(.upload).foregroundStyle(style.p.ink) }
                }
                .frame(width: 48, height: 48)
                .background(style.p.surface3, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.importing ? (model.importProgress.total > 1 ? "Adding \(min(model.importProgress.done + 1, model.importProgress.total)) of \(model.importProgress.total)…" : "Adding your book…") : "Upload your material").font(.headline).foregroundStyle(style.p.ink)
                    Text("PDFs or text files. Pick as many as you like.").font(.footnote).foregroundStyle(style.p.muted)
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(style.p.ink.opacity(0.22), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])))
            .contentShape(Rectangle())
        }
        .buttonStyle(.press)
        .disabled(model.importing)
    }

    @ViewBuilder private var shelf: some View {
        if shown.isEmpty {
            VStack(spacing: 6) {
                Text(books.isEmpty ? "No books yet" : "No books match").font(.headline).foregroundStyle(style.p.ink)
                Text(books.isEmpty ? "Upload a PDF or text file, or paste some text to start reading." : "Try another search or filter.")
                    .font(.subheadline).foregroundStyle(style.p.muted)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity).padding(.vertical, 40)
        } else if grid {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: 3), spacing: 20) {
                ForEach(shown) { BookTile(book: $0) }
            }
        } else {
            LazyVStack(spacing: 0) { ForEach(shown) { BookRow(book: $0) } }
        }
    }
}

private struct BookRow: View {
    @Environment(AppModel.self) private var model
    @Environment(Style.self) private var style
    let book: Book
    @State private var confirmRemove = false

    var body: some View {
        let picked = model.selection.contains(book.id)
        HStack(spacing: 16) {
            Button { model.selecting ? model.toggleSelected(book) : model.open(book) } label: {
                HStack(spacing: 16) {
                    if model.selecting { SelectMark(on: picked).transition(.scale.combined(with: .opacity)) }
                    Cover(book: book, radius: 6).frame(width: 56)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(book.title).font(.body).foregroundStyle(style.p.ink).lineLimit(2)
                        Text(book.byline + (book.status == .reading ? " · \(book.progress)%" : ""))
                            .font(.footnote).foregroundStyle(style.p.muted)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.press)
            .accessibilityLabel("\(book.title), \(book.byline), \(book.status.label)")
            if !model.selecting {
                Menu { BookMenu(book: book, confirmRemove: $confirmRemove) } label: {
                    Icon(.more, .md).foregroundStyle(style.p.muted).frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .accessibilityLabel("Options for \(book.title)")
            }
        }
        .padding(.vertical, 12)
        .overlay(alignment: .bottom) { Rectangle().fill(style.p.line).frame(height: 1) }
        .removeBookDialog(book, isPresented: $confirmRemove)
    }
}
