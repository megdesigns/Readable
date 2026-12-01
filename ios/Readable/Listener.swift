import AVFoundation
import MediaPlayer
import Observation

/// Reads passages aloud. Gemini voices come from Latch's voice server; each passage is
/// one clip, and while one plays the next two are fetched so reading runs on. If the
/// server can't answer, the phone's own voice takes over.
@MainActor @Observable
final class Listener {
    #if DEBUG
    static let voices = ["Charon", "Orus", "Iapetus", "Algieba", "Puck", "Kore", "Aoede", "Sulafat"]
    #else
    static let voices: [String] = []
    #endif
    static let systemVoice = "This iPhone"
    private static let endpoint = URL(string: "https://latch-reader.netlify.app/api/speak")!

    enum Status { case idle, loading, playing, paused }

    private(set) var status: Status = .idle
    private(set) var bookID: String?
    private(set) var index = -1

    var voice: String = {
        let saved = UserDefaults.standard.string(forKey: "voice") ?? ""
        return Listener.voices.contains(saved) ? saved : Listener.systemVoice
    }() {
        didSet {
            UserDefaults.standard.set(voice, forKey: "voice")
            if oldValue != voice, status != .idle, let bookID { clips.removeAll(); start(bookID, index) }
        }
    }

    /// How fast passages are read: 1 is normal.
    static let rates: [Double] = [0.8, 1, 1.25, 1.5]
    var rate: Double = {
        let saved = UserDefaults.standard.double(forKey: "listenRate")
        return Listener.rates.contains(saved) ? saved : 1
    }() {
        didSet {
            UserDefaults.standard.set(rate, forKey: "listenRate")
            player?.rate = Float(rate)
            // The iPhone voice only takes a new speed on a new passage, so restart this one.
            if oldValue != rate, synth.isSpeaking, status == .playing, let bookID { start(bookID, index) }
        }
    }

    /// The iPhone voice to read with (an `AVSpeechSynthesisVoice` identifier), or nil for the default.
    var deviceVoice: String? = UserDefaults.standard.string(forKey: "deviceVoice") {
        didSet {
            UserDefaults.standard.set(deviceVoice, forKey: "deviceVoice")
            if oldValue != deviceVoice, synth.isSpeaking, status == .playing, let bookID { start(bookID, index) }
        }
    }

    /// The better voices installed on this iPhone in the reader's language, best first.
    /// More can be downloaded in Settings → Accessibility → Spoken Content → Voices.
    static var deviceVoices: [AVSpeechSynthesisVoice] {
        let lang = Locale.current.language.languageCode?.identifier ?? "en"
        let all = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix(lang) }
        let good = all.filter { $0.quality != .default }
        return (good.isEmpty ? all : good)
            .sorted { ($0.quality.rawValue, $0.name) > ($1.quality.rawValue, $1.name) }
    }

    var deviceVoiceName: String {
        guard let deviceVoice, let v = AVSpeechSynthesisVoice(identifier: deviceVoice) else { return "Default" }
        return v.name
    }

    var passages: ((String) -> [Passage])?
    var titleFor: ((String) -> String)?
    /// Reading moved on by itself, so the reader can follow.
    var onAdvance: ((String, Int) -> Void)?
    /// The chosen voice couldn't be reached, so the iPhone's voice is reading instead.
    var onFallback: ((String) -> Void)?

    private var player: AVAudioPlayer?
    private let synth = AVSpeechSynthesizer()
    private let relay = Relay()
    private var clips: [String: Task<Data, Error>] = [:]
    private var turn = 0
    private var followTask: Task<Void, Never>?

    init() {
        relay.finished = { [weak self] in self?.advance() }
        synth.delegate = relay
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in self?.resume(); return .success }
        center.pauseCommand.addTarget { [weak self] _ in self?.pause(); return .success }
        center.nextTrackCommand.addTarget { [weak self] _ in self?.advance(); return .success }
    }

    var isActive: Bool { status != .idle }
    func isReading(_ bookID: String, _ index: Int) -> Bool { isActive && self.bookID == bookID && self.index == index && status != .paused }

    /// How far through the current passage the voice is (0…1).
    var clipProgress: Double {
        guard let player, player.duration > 0 else { return 0 }
        return player.currentTime / player.duration
    }

    func toggle(_ bookID: String, _ index: Int) {
        if isReading(bookID, index) { pause() }
        else if status == .paused, self.bookID == bookID, self.index == index { resume() }
        else { start(bookID, index) }
    }

    func pause() {
        player?.pause()
        if synth.isSpeaking { synth.pauseSpeaking(at: .word) }
        if status != .idle { status = .paused }
        nowPlaying()
    }

    func resume() {
        guard status == .paused else { return }
        if let player { player.play() } else if synth.isPaused { synth.continueSpeaking() }
        status = .playing
        nowPlaying()
    }

    func stop() {
        turn += 1
        player?.stop(); player = nil
        synth.stopSpeaking(at: .immediate)
        status = .idle
        index = -1
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    /// The reader moved by hand: if reading aloud, carry on from there.
    func follow(_ bookID: String, _ index: Int) {
        guard status == .playing || status == .loading, self.bookID == bookID, self.index != index else { return }
        // Wait for the swipe to settle, so flicking past pages doesn't ask for a clip for each one.
        player?.stop(); player = nil
        synth.stopSpeaking(at: .immediate)
        turn += 1
        status = .loading
        self.index = index
        followTask?.cancel()
        followTask = Task {
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            start(bookID, index)
        }
    }

    private func advance() {
        guard let bookID, let all = passages?(bookID), index + 1 < all.count else { return stop() }
        onAdvance?(bookID, index + 1)
        start(bookID, index + 1)
    }

    private func start(_ bookID: String, _ index: Int) {
        turn += 1
        let mine = turn
        player?.stop(); player = nil
        synth.stopSpeaking(at: .immediate)
        self.bookID = bookID
        self.index = index
        guard let all = passages?(bookID), all.indices.contains(index) else { return stop() }
        try? AVAudioSession.sharedInstance().setActive(true)
        let text = all[index].text
        if voice == Self.systemVoice || !Self.voices.contains(voice) { return speakOnDevice(text) }
        status = .loading
        nowPlaying()
        Task {
            do {
                let data = try await fetch(bookID, index, text)
                guard mine == turn else { return }
                let p = try AVAudioPlayer(data: data)
                p.delegate = relay
                p.enableRate = true
                p.rate = Float(rate)
                player = p
                p.play()
                status = .playing
                nowPlaying()
                for ahead in [index + 1, index + 2] where all.indices.contains(ahead) { _ = clip(bookID, ahead, all[ahead].text) }
            } catch {
                guard mine == turn else { return }
                onFallback?(voice)
                speakOnDevice(text)
            }
        }
    }

    /// A clip in the chosen voice, asking again (up to three tries) before giving up.
    private func fetch(_ bookID: String, _ index: Int, _ text: String) async throws -> Data {
        var wait = 0.6
        for attempt in 1...3 {
            do { return try await clip(bookID, index, text).value } catch {
                clips["\(voice)|\(bookID)|\(index)"] = nil   // don't keep a failed clip around
                if attempt == 3 || Task.isCancelled { throw error }
                try await Task.sleep(for: .seconds(wait)); wait *= 2
            }
        }
        throw URLError(.badServerResponse)
    }

    private func speakOnDevice(_ text: String) {
        let u = AVSpeechUtterance(string: text)
        if let deviceVoice, let v = AVSpeechSynthesisVoice(identifier: deviceVoice) { u.voice = v }
        // Map 0.8–1.5× onto the synthesizer's scale around its natural rate.
        let natural = Double(AVSpeechUtteranceDefaultSpeechRate)
        let scaled = rate >= 1 ? natural + (rate - 1) * (Double(AVSpeechUtteranceMaximumSpeechRate) - natural) * 0.5
                               : natural * rate
        u.rate = Float(min(max(scaled, Double(AVSpeechUtteranceMinimumSpeechRate)), Double(AVSpeechUtteranceMaximumSpeechRate)))
        synth.speak(u)
        status = .playing
        nowPlaying()
    }

    private func clip(_ bookID: String, _ index: Int, _ text: String) -> Task<Data, Error> {
        let key = "\(voice)|\(bookID)|\(index)"
        if let existing = clips[key] { return existing }
        var c = URLComponents(url: Self.endpoint, resolvingAgainstBaseURL: false)!
        c.queryItems = [URLQueryItem(name: "v", value: voice), URLQueryItem(name: "t", value: String(text.prefix(1800)))]
        let url = c.url!
        let task = Task<Data, Error> {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200, !data.isEmpty else { throw URLError(.badServerResponse) }
            return data
        }
        clips[key] = task
        for k in clips.keys {   // keep only what is near
            let parts = k.split(separator: "|")
            if parts.count == 3, String(parts[0]) != voice || String(parts[1]) != bookID || (Int(parts[2]) ?? 0) < index - 2 { clips[k] = nil }
        }
        return task
    }

    private func nowPlaying() {
        guard let bookID else { return }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: titleFor?(bookID) ?? "Readable",
            MPMediaItemPropertyArtist: "Readable · \(voice)",
            MPNowPlayingInfoPropertyPlaybackRate: status == .playing ? rate : 0.0,
        ]
    }
}

private final class Relay: NSObject, AVAudioPlayerDelegate, AVSpeechSynthesizerDelegate {
    var finished: (@MainActor () -> Void)?
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) { Task { @MainActor in self.finished?() } }
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) { Task { @MainActor in self.finished?() } }
}
