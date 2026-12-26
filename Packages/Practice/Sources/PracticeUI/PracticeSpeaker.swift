import AVFoundation
import Foundation

/// Plays Mandarin audio. The app can pass its own (e.g. a wrapper over its `Speaker`).
@MainActor
public protocol PracticeSpeaking: AnyObject {
    func speak(_ text: String, slow: Bool)
    func stop()
}

/// Default zh-CN voice via AVSpeechSynthesizer. Picks the best installed voice (Enhanced/Premium if downloaded).
@MainActor
public final class PracticeSpeaker: PracticeSpeaking {
    public static let shared = PracticeSpeaker()
    private let synth = AVSpeechSynthesizer()
    private lazy var voice: AVSpeechSynthesisVoice? = {
        let zh = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "zh-CN" }
        return zh.max { $0.quality.rawValue < $1.quality.rawValue } ?? AVSpeechSynthesisVoice(language: "zh-CN")
    }()

    public init() {}

    public func speak(_ text: String, slow: Bool = false) {
        guard !text.isEmpty else { return }
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        if session.category != .playback { try? session.setCategory(.playback, options: [.duckOthers]) }
        try? session.setActive(true)
        #endif
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
        let u = AVSpeechUtterance(string: text)
        u.voice = voice
        u.rate = slow ? 0.28 : 0.42
        u.preUtteranceDelay = 0.05
        synth.speak(u)
    }

    public func stop() { synth.stopSpeaking(at: .immediate) }
}
