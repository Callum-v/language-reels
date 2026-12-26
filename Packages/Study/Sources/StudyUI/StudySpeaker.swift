#if canImport(AVFoundation)
import AVFoundation

/// Speaks Mandarin text with the system zh-CN voice. Main-actor only.
@MainActor
public final class StudySpeaker {
    public static let shared = StudySpeaker()
    private let synth = AVSpeechSynthesizer()
    private var sessionConfigured = false

    public init() {}

    public func speak(_ text: String, rate: Float = 0.42) {
        #if os(iOS)
        if !sessionConfigured {
            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            sessionConfigured = true
        }
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(language: "zh-CN")
        u.rate = rate
        synth.speak(u)
    }

    public func stop() {
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
    }
}
#else
/// No-op fallback for platforms without AVFoundation (e.g. Linux builds).
@MainActor
public final class StudySpeaker {
    public static let shared = StudySpeaker()
    public init() {}
    public func speak(_ text: String, rate: Float = 0.42) {}
    public func stop() {}
}
#endif
