import AVFoundation

/// Speaks Mandarin text with the system zh-CN voice.
@MainActor
final class Speaker {
    static let shared = Speaker()
    private let synth = AVSpeechSynthesizer()

    /// Best installed Mandarin voice (Enhanced/Premium if downloaded), else the default.
    private lazy var voice: AVSpeechSynthesisVoice? = {
        let all = AVSpeechSynthesisVoice.speechVoices()
        let cn = all.filter { $0.language == "zh-CN" }
        let anyZh = all.filter { $0.language.hasPrefix("zh") }
        let pool = cn.isEmpty ? anyZh : cn
        return pool.max { $0.quality.rawValue < $1.quality.rawValue }
            ?? AVSpeechSynthesisVoice(language: "zh-CN")
            ?? AVSpeechSynthesisVoice(language: "zh-TW")
    }()

    private init() {}

    func speak(_ text: String, rate: Float = 0.42) {
        guard !text.isEmpty else { return }
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
        // Play even with the silent switch on; keep the feed's existing .playback session as is.
        // The session is configured off the main thread; speech starts once it is ready.
        AudioSession.prepareForSpeech { [weak self] in
            self?.utter(text, rate: rate)
        }
    }

    private func utter(_ text: String, rate: Float) {
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
        let u = AVSpeechUtterance(string: text)
        u.voice = voice
        u.rate = rate
        synth.speak(u)
    }
}
