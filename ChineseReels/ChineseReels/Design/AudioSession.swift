import AVFoundation

/// Single owner of `AVAudioSession` configuration.
///
/// `setCategory` / `setActive` can block for a noticeable time (they round-trip to the
/// media server), and the runtime warns when they run on the main thread. Every call goes
/// through one serial background queue, so requests still apply in the order they were made
/// (e.g. the feed's `.playback` always lands before a later sound-effect check reads it).
enum AudioSession {
    private static let queue = DispatchQueue(label: "audio.session", qos: .userInitiated)

    /// Video feed: `.playback` so reels are audible with the silent switch on.
    static func configureForVideoPlayback() {
        queue.async {
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.playback, mode: .moviePlayback)
            try? session.setActive(true)
        }
    }

    /// Text-to-speech: make sure the session is `.playback` (keeping the feed's existing
    /// `.playback` session and mode as they are) and active, then run `completion` on the main actor.
    static func prepareForSpeech(then completion: @escaping @MainActor @Sendable () -> Void) {
        queue.async {
            let session = AVAudioSession.sharedInstance()
            if session.category != .playback { try? session.setCategory(.playback) }
            try? session.setActive(true)
            Task { @MainActor in completion() }
        }
    }

    /// UI sound effects: `.ambient` + mix with others, unless the app already chose
    /// `.playback` (video / TTS) or `.playAndRecord`, which are left untouched.
    static func configureAmbientIfUnclaimed() {
        queue.async {
            let session = AVAudioSession.sharedInstance()
            if session.category == .playback || session.category == .playAndRecord { return }
            try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        }
    }
}
