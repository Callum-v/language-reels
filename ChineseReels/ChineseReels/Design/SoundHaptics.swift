//
//  SoundHaptics.swift
//  ChineseReels
//
//  Low-latency UI sound effects + matching haptics.
//
//  Sounds live in the app bundle as <file>.caf (preferred) or <file>.wav:
//  card_flip, correct, wrong, level_up, streak, word_added, tap
//  (generated procedurally by PolishAssets/tools/make_sounds.py, CC0).
//
//  Usage
//  -----
//      // Fire-and-forget, sound + haptic:
//      SoundHaptics.shared.play(.correct)
//
//      // Only one half:
//      SoundHaptics.shared.sound(.tap)
//      SoundHaptics.shared.haptic(.wrong)
//
//      // Declaratively, whenever a value changes:
//      Text(card.hanzi)
//          .soundHaptic(.cardFlip, trigger: isFlipped)
//
//      // Optional: warm up players/generators early (e.g. in App.init or .task):
//      SoundHaptics.shared.preload()
//
//  Settings
//  --------
//  Respects UserDefaults keys "soundsEnabled" and "hapticsEnabled"
//  (both default to true). Bind with:
//      @AppStorage(SoundHaptics.soundsEnabledKey) var soundsEnabled = true
//      @AppStorage(SoundHaptics.hapticsEnabledKey) var hapticsEnabled = true
//  or drop `SoundSettingsRow()` into a settings Form.
//
//  Audio session
//  -------------
//  If nobody has configured the session yet, it is set to .ambient with
//  .mixWithOthers so UI sounds never interrupt other audio. If the app has
//  already chosen .playback / .playAndRecord (reel video, Speaker TTS), the
//  category is left untouched and sounds simply play on top.
//

import AVFoundation
import SwiftUI
import UIKit

@MainActor
final class SoundHaptics {
    static let shared = SoundHaptics()

    static let soundsEnabledKey = "soundsEnabled"
    static let hapticsEnabledKey = "hapticsEnabled"

    enum Cue: String, CaseIterable {
        case cardFlip, correct, wrong, levelUp, streak, wordAdded, tap

        /// Bundle resource name (without extension).
        var fileName: String {
            switch self {
            case .cardFlip: return "card_flip"
            case .correct: return "correct"
            case .wrong: return "wrong"
            case .levelUp: return "level_up"
            case .streak: return "streak"
            case .wordAdded: return "word_added"
            case .tap: return "tap"
            }
        }

        /// Per-cue level on top of the master volume (taps are quieter).
        var gain: Float {
            switch self {
            case .tap: return 0.6
            case .cardFlip: return 0.85
            default: return 1.0
            }
        }
    }

    /// Master volume for all cues.
    var volume: Float = 0.6

    var soundsEnabled: Bool {
        get { defaults.bool(forKey: Self.soundsEnabledKey) }
        set { defaults.set(newValue, forKey: Self.soundsEnabledKey) }
    }

    var hapticsEnabled: Bool {
        get { defaults.bool(forKey: Self.hapticsEnabledKey) }
        set { defaults.set(newValue, forKey: Self.hapticsEnabledKey) }
    }

    // MARK: - Private state

    private let defaults: UserDefaults
    /// Small round-robin pool per cue so rapid repeats (taps) can overlap.
    private var pools: [Cue: [AVAudioPlayer]] = [:]
    private var nextIndex: [Cue: Int] = [:]
    private var didLoad = false
    private var didConfigureSession = false

    private let selection = UISelectionFeedbackGenerator()
    private let notification = UINotificationFeedbackGenerator()
    private let light = UIImpactFeedbackGenerator(style: .light)
    private let medium = UIImpactFeedbackGenerator(style: .medium)
    private let heavy = UIImpactFeedbackGenerator(style: .heavy)
    private let rigid = UIImpactFeedbackGenerator(style: .rigid)

    private init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [
            Self.soundsEnabledKey: true,
            Self.hapticsEnabledKey: true,
        ])
    }

    // MARK: - Public API

    /// Loads all players and primes haptic engines. Safe to call repeatedly.
    func preload() {
        loadPlayersIfNeeded()
        prepareHaptics()
    }

    /// Plays the cue's sound and its matching haptic (each gated by settings).
    func play(_ cue: Cue) {
        haptic(cue)
        sound(cue)
    }

    /// Plays only the sound for `cue`.
    func sound(_ cue: Cue) {
        guard soundsEnabled else { return }
        configureSessionIfNeeded()
        loadPlayersIfNeeded()
        guard let pool = pools[cue], !pool.isEmpty else { return }

        let i = nextIndex[cue, default: 0] % pool.count
        nextIndex[cue] = i + 1
        let player = pool[i]
        player.volume = volume * cue.gain
        player.currentTime = 0
        player.play()
    }

    /// Plays only the haptic for `cue`.
    func haptic(_ cue: Cue) {
        guard hapticsEnabled else { return }
        switch cue {
        case .tap:
            selection.selectionChanged()
            selection.prepare()
        case .cardFlip:
            light.impactOccurred(intensity: 0.7)
            light.prepare()
        case .wordAdded:
            medium.impactOccurred()
            medium.prepare()
        case .correct:
            notification.notificationOccurred(.success)
            notification.prepare()
        case .wrong:
            notification.notificationOccurred(.error)
            notification.prepare()
        case .levelUp:
            notification.notificationOccurred(.success)
            rigid.prepare()
            // Echo the 4-note arpeggio (notes ~85 ms apart) with crisp taps.
            Task { @MainActor in
                for intensity: CGFloat in [0.6, 0.8, 1.0] {
                    try? await Task.sleep(for: .milliseconds(85))
                    self.rigid.impactOccurred(intensity: intensity)
                }
            }
        case .streak:
            heavy.impactOccurred()
            light.prepare()
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(180))
                self.light.impactOccurred()
            }
        }
    }

    // MARK: - Setup

    private func configureSessionIfNeeded() {
        guard !didConfigureSession else { return }
        didConfigureSession = true
        // Off the main thread; doesn't override a category the app chose deliberately (video / TTS).
        AudioSession.configureAmbientIfUnclaimed()
    }

    private func loadPlayersIfNeeded() {
        guard !didLoad else { return }
        didLoad = true
        for cue in Cue.allCases {
            // Synchronized folders flatten resources into the bundle root, but
            // a folder reference would keep "Sounds/"; try both.
            guard let url = Bundle.main.url(forResource: cue.fileName, withExtension: "caf")
                ?? Bundle.main.url(forResource: cue.fileName, withExtension: "caf", subdirectory: "Sounds")
                ?? Bundle.main.url(forResource: cue.fileName, withExtension: "wav")
                ?? Bundle.main.url(forResource: cue.fileName, withExtension: "wav", subdirectory: "Sounds")
            else {
                #if DEBUG
                print("SoundHaptics: missing sound resource \(cue.fileName).caf/.wav")
                #endif
                continue
            }
            let copies = (cue == .tap || cue == .cardFlip) ? 3 : 2
            var pool: [AVAudioPlayer] = []
            for _ in 0..<copies {
                if let p = try? AVAudioPlayer(contentsOf: url) {
                    p.volume = volume * cue.gain
                    p.prepareToPlay()
                    pool.append(p)
                }
            }
            pools[cue] = pool
        }
    }

    private func prepareHaptics() {
        selection.prepare()
        notification.prepare()
        light.prepare()
        medium.prepare()
    }
}

// MARK: - SwiftUI convenience

private struct SoundHapticModifier<Trigger: Equatable>: ViewModifier {
    let cue: SoundHaptics.Cue
    let trigger: Trigger

    func body(content: Content) -> some View {
        content.onChange(of: trigger) { _, _ in
            SoundHaptics.shared.play(cue)
        }
    }
}

extension View {
    /// Plays `cue` (sound + haptic) every time `trigger` changes.
    @MainActor
    func soundHaptic(_ cue: SoundHaptics.Cue, trigger: some Equatable) -> some View {
        modifier(SoundHapticModifier(cue: cue, trigger: trigger))
    }
}
