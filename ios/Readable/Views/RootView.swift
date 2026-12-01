import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(Style.self) private var style

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            if model.route != .account { TopBar() }
            if model.searching { SearchBar().transition(.move(edge: .top).combined(with: .opacity)) }
            ZStack {
                switch model.route {
                case .home: HomeView()
                case .library: LibraryView()
                case .saved: SavedView()
                case .reader: ReaderView()
                case .account: AccountView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(style.p.bg.ignoresSafeArea())
        .overlay(alignment: .bottom) {
            if model.route != .reader && model.route != .account && !(model.route == .home && !hasBooks) {
                // The blur runs to the screen edge; the dock stays clear of the home indicator.
                ZStack(alignment: .bottom) {
                    EdgeBlur().ignoresSafeArea(edges: .bottom)
                    Dock().padding(.bottom, 10)
                }
            }
        }
        .overlay(alignment: .bottom) {
            if let toast = model.toast {
                Text(toast)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(style.p.onInk)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(style.p.ink, in: Capsule())
                    .padding(.bottom, 84)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .allowsHitTesting(false)
            }
        }
        .animation(.snappy(duration: 0.25), value: model.toast)
        .animation(.snappy(duration: 0.25), value: model.searching)
        .sheet(item: $model.noteDraft) { NoteSheet(draft: $0) }
        .sheet(isPresented: $model.showPaste) { PasteSheet() }
        .sheet(item: $model.shareItem) { ShareSheet(item: $0) }
        .sheet(isPresented: $model.showProgress) { ProgressSheet() }
        .sheet(item: $model.explain) { ExplainSheet(request: $0) }
        .fullScreenCover(isPresented: $model.showOnboarding) { OnboardingView() }
        .sheet(isPresented: $model.showStyle) { StyleSheet() }
        .sheet(isPresented: $model.showContents) { if let book = model.currentBook { ContentsSheet(book: book) } }
        // Files shared to Readable ("Open in…" / share sheet from the Files app). Several can
        // arrive one after another, so they're gathered for a moment and added together.
        .onOpenURL { url in model.receive(url) }
        .task { model.addStartersIfNeeded() }
        .alert("Couldn’t add that", isPresented: Binding(get: { model.alert != nil }, set: { if !$0 { model.alert = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(model.alert ?? "") }
        #if DEBUG
        // `-seedBooks /path/to/folder` loads the .txt files in a folder, for testing.
        .task {
            let args = ProcessInfo.processInfo.arguments
            guard books.isEmpty, let i = args.firstIndex(of: "-seedBooks"), i + 1 < args.count else { return }
            let dir = URL(fileURLWithPath: args[i + 1])
            let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
            model.importFiles(files.filter { $0.pathExtension == "txt" }.sorted { $0.lastPathComponent < $1.lastPathComponent })
        }
        #endif
    }

    @Query private var books: [Book]
    private var hasBooks: Bool { !books.isEmpty }
}

// MARK: - Top bar

private struct TopBar: View {
    @Environment(AppModel.self) private var model
    @Environment(Style.self) private var style

    var body: some View {
        HStack(spacing: 4) {
            if model.route == .reader {
                Button { model.go(.home) } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .semibold))
                        Text("Home").font(.subheadline.weight(.semibold))
                    }
                    .foregroundStyle(style.p.ink)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.press)
                .accessibilityLabel("Back to home")
            } else {
                Button { model.go(.home) } label: {
                    HStack(spacing: 8) {
                        Image("Logo").resizable().frame(width: 36, height: 36)
                            .clipShape(Circle()).overlay(Circle().strokeBorder(style.p.line))
                        Text("Readable").font(.headline.weight(.bold)).foregroundStyle(style.p.ink)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.press)
                .accessibilityLabel("Readable, home")
            }
            Spacer()
            if model.route == .reader {
                CircleIconButton(icon: .library, label: "Library") { model.go(.library) }
            }
            if model.route == .library || model.route == .saved {
                CircleIconButton(icon: model.searching ? .close : .search, label: model.searching ? "Close search" : "Search",
                                 active: model.searching) {
                    model.searching.toggle()
                    if !model.searching { model.query = "" }
                }
            }
            CircleIconButton(icon: style.theme.isDark ? .sun : .moon,
                             label: style.theme.isDark ? "Switch to a light background" : "Switch to a dark background") {
                style.flipLightDark(); Haptics.tap()
            }
            if model.route != .reader { AccountButton() }
        }
        .padding(.leading, 16).padding(.trailing, 10)
        .padding(.vertical, 4)
        .overlay(alignment: .bottom) { Rectangle().fill(style.p.line).frame(height: 1) }
    }
}

/// Opens settings from any main screen.
private struct AccountButton: View {
    @Environment(AppModel.self) private var model
    @Environment(Style.self) private var style

    var body: some View {
        Button { model.openAccount() } label: {
            Image(systemName: "gearshape.fill").font(.system(size: 16)).foregroundStyle(style.p.ink)
                .frame(width: 36, height: 36).background(style.p.surface3, in: Circle())
                .overlay(Circle().strokeBorder(style.p.line2))
            .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.press)
        .accessibilityLabel("Settings")
    }
}

/// Appears under the top bar only while searching.
private struct SearchBar: View {
    @Environment(AppModel.self) private var model
    @Environment(Style.self) private var style
    @FocusState private var focused: Bool

    var body: some View {
        @Bindable var model = model
        HStack(spacing: 8) {
            Icon(.search, .md).foregroundStyle(style.p.muted)
            TextField(model.route == .saved ? "Search saved" : "Search library", text: $model.query)
                .font(.body).foregroundStyle(style.p.ink)
                .focused($focused)
                .submitLabel(.search)
                .autocorrectionDisabled()
            if !model.query.isEmpty {
                Button { model.query = "" } label: { Icon(.close, .md).foregroundStyle(style.p.muted).frame(width: 44, height: 44) }
                    .buttonStyle(.press).accessibilityLabel("Clear search")
            }
        }
        .padding(.leading, 12)
        .frame(minHeight: 44)
        .background(style.p.surface2, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(style.p.line))
        .padding(.horizontal, 16).padding(.top, 8)
        .onAppear { focused = true }
    }
}

// MARK: - Bottom bar

private struct Dock: View {
    @Environment(AppModel.self) private var model
    @Environment(Style.self) private var style
    @Query private var books: [Book]

    @State private var confirmRemove = false

    var body: some View {
        if model.route == .library && model.selecting { selectionBar } else { dock }
    }

    /// While choosing books: select all, and remove the chosen ones.
    private var selectionBar: some View {
        let count = model.selection.count
        let all = count == books.count
        return HStack(spacing: 6) {
            Button {
                withAnimation(.snappy(duration: 0.2)) { model.selection = all ? [] : Set(books.map(\.id)) }
            } label: {
                Text(all ? "Select none" : "Select all").font(.subheadline.weight(.semibold)).foregroundStyle(style.p.ink)
                    .padding(.horizontal, 16).frame(minHeight: 44).contentShape(Capsule())
            }
            .buttonStyle(.press)
            Button { confirmRemove = true } label: {
                HStack(spacing: 6) {
                    Image(systemName: "trash").font(.system(size: 15, weight: .semibold))
                    Text(count == 0 ? "Remove" : "Remove \(count)")
                }
                .font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                .padding(.horizontal, 16).frame(minHeight: 44)
                .background(Color(hex: 0xD93A3F), in: Capsule())
            }
            .buttonStyle(.press)
            .disabled(count == 0).opacity(count == 0 ? 0.45 : 1)
        }
        .padding(6)
        .background(style.p.surface2, in: Capsule())
        .overlay(Capsule().strokeBorder(style.p.line))
        .shadow(color: .black.opacity(style.theme.isDark ? 0.3 : 0.12), radius: 15, y: 10)
        .confirmationDialog(count == 1 ? "Remove this book?" : "Remove \(count) books?", isPresented: $confirmRemove, titleVisibility: .visible) {
            Button(count == 1 ? "Remove book" : "Remove \(count) books", role: .destructive) { model.removeSelected() }
        } message: { Text("Anything you saved from them stays in Saved.") }
    }

    private var dock: some View {
        HStack(spacing: 10) {
            if model.route == .library {
                Button { model.go(.home) } label: {
                    Icon(.home).foregroundStyle(style.p.ink)
                        .frame(width: 56, height: 56)
                        .background(style.p.surface2, in: Circle())
                        .overlay(Circle().strokeBorder(style.p.line))
                        .contentShape(Circle())
                }
                .buttonStyle(.press)
                .accessibilityLabel("Home")
                .shadow(color: .black.opacity(style.theme.isDark ? 0.3 : 0.12), radius: 15, y: 10)
            }
            HStack(spacing: 6) {
                if model.route == .library {
                    item(.plus, "Add") { model.showImporter = true }
                } else {
                    item(.home, "Home", selected: model.route == .home) { model.go(.home) }
                }
                if !books.isEmpty {
                    item(.playSolid, "Continue", iconSize: .sm) { model.continueReading() }
                }
            }
            .padding(6)
            .background(style.p.surface2, in: Capsule())
            .overlay(Capsule().strokeBorder(style.p.line))
            .shadow(color: .black.opacity(style.theme.isDark ? 0.3 : 0.12), radius: 15, y: 10)
        }
    }

    private func item(_ icon: Ic, _ label: String, selected: Bool = false, iconSize: IconSize = .lg, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) { Icon(icon, iconSize); Text(label) }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(selected ? style.p.onInk : style.p.ink)
                .padding(.leading, 14).padding(.trailing, 16)
                .frame(minHeight: 44)
                .background(selected ? style.p.ink : .clear, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.press)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
