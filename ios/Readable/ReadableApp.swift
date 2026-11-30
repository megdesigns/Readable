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
        let config = ModelConfiguration(cloudKitDatabase: .none)
        let container = try! ModelContainer(for: Book.self, Keepsake.self, configurations: config)
        self.container = container
        _model = State(initialValue: AppModel(context: container.mainContext))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .environment(style)
                .environment(account)
                .preferredColorScheme(style.theme.isDark ? .dark : .light)
                .tint(style.p.ink)
        }
        .modelContainer(container)
    }
}
