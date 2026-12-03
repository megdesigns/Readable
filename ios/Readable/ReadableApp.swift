import AVFoundation
import SwiftData
import SwiftUI

@main
struct ReadableApp: App {
    let container: ModelContainer
    @State private var model: AppModel
    @State private var style = Style()
    @State private var account = Account()

    init() {
        // Keep "Listen" playing with the screen locked or the app in the background.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        // Stored on this phone for now. To sync through iCloud, add the iCloud (CloudKit)
        // capability with your team in Xcode and change `.none` to `.automatic`.
        let container = Self.openLibrary()
        self.container = container
        _model = State(initialValue: AppModel(context: container.mainContext))
    }

    /// Opens the library saved on this iPhone. If it can't be opened (say, an update changed
    /// how books are stored and the old file won't load), the old file is set aside rather
    /// than deleted and a fresh library starts, so the app opens instead of crashing.
    private static func openLibrary() -> ModelContainer {
        let config = ModelConfiguration(cloudKitDatabase: .none)
        if let container = try? ModelContainer(for: Book.self, Keepsake.self, configurations: config) {
            return container
        }
        let store = config.url
        let stamp = Int(Date().timeIntervalSince1970)
        for suffix in ["", "-shm", "-wal"] {
            let file = URL(fileURLWithPath: store.path + suffix)
            let kept = URL(fileURLWithPath: store.path + ".unreadable-\(stamp)" + suffix)
            try? FileManager.default.moveItem(at: file, to: kept)
        }
        if let container = try? ModelContainer(for: Book.self, Keepsake.self, configurations: config) {
            return container
        }
        // Last resort: a library that lasts until the app closes.
        let memory = ModelConfiguration(isStoredInMemoryOnly: true)
        return try! ModelContainer(for: Book.self, Keepsake.self, configurations: memory)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .background(SystemThemeBridge())
                .environment(model)
                .environment(style)
                .environment(account)
                .modifier(PreferredScheme(style: style))
                .tint(style.p.ink)
        }
        .modelContainer(container)
    }
}

/// A chosen background locks the screen to light or dark. Until then, nothing is forced.
private struct PreferredScheme: ViewModifier {
    var style: Style

    func body(content: Content) -> some View {
        if style.followsSystem {
            content
        } else {
            content.preferredColorScheme(style.theme.isDark ? .dark : .light)
        }
    }
}

/// While the reader hasn't picked a background, match Light or Dark Mode on the phone.
private struct SystemThemeBridge: UIViewControllerRepresentable {
    @Environment(Style.self) private var style

    func makeUIViewController(context: Context) -> SystemThemeObserver {
        let observer = SystemThemeObserver()
        observer.onChange = { style.applySystem($0) }
        return observer
    }

    func updateUIViewController(_ observer: SystemThemeObserver, context: Context) {
        observer.onChange = { style.applySystem($0) }
    }
}

private final class SystemThemeObserver: UIViewController {
    var onChange: ((ColorScheme) -> Void)?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.isUserInteractionEnabled = false
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _) in
            self.report()
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        report()
    }

    private func report() {
        switch traitCollection.userInterfaceStyle {
        case .dark: onChange?(.dark)
        case .light: onChange?(.light)
        default: break
        }
    }
}
