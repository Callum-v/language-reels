import Foundation
import Observation
import PracticeCore

/// Persists tone stats, settings and recent results in UserDefaults (small JSON blobs).
@MainActor
@Observable
public final class PracticeStore {
    public static let shared = PracticeStore()

    public var toneStats: ToneStats { didSet { save(toneStats, "toneStats") } }
    /// Beginner mode for typing: tones optional.
    public var requireTones: Bool { didSet { defaults.set(requireTones, forKey: key("requireTones")) } }
    /// Listening quiz answers as hanzi instead of English.
    public var listenWithHanzi: Bool { didSet { defaults.set(listenWithHanzi, forKey: key("listenWithHanzi")) } }
    public private(set) var recent: [PracticeResult] { didSet { save(recent, "recent") } }
    /// Hanzi missed recently; listening/typing ask these first.
    public private(set) var weakWords: [String] { didSet { save(weakWords, "weak") } }

    private let defaults: UserDefaults
    private let prefix = "practice."

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        func load<T: Decodable>(_ k: String) -> T? {
            defaults.data(forKey: "practice." + k).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
        }
        toneStats = load("toneStats") ?? ToneStats()
        recent = load("recent") ?? []
        weakWords = load("weak") ?? []
        requireTones = defaults.object(forKey: "practice.requireTones") as? Bool ?? true
        listenWithHanzi = defaults.bool(forKey: "practice.listenWithHanzi")
    }

    public func record(_ result: PracticeResult, correctHanzi: [String]) {
        recent.insert(result, at: 0)
        if recent.count > 30 { recent.removeLast(recent.count - 30) }
        var weak = weakWords.filter { !correctHanzi.contains($0) }
        for m in result.missed.map(\.hanzi) where !weak.contains(m) { weak.insert(m, at: 0) }
        weakWords = Array(weak.prefix(50))
    }

    public func best(for mode: PracticeMode) -> PracticeResult? {
        recent.filter { $0.mode == mode }.max { $0.accuracy < $1.accuracy }
    }

    private func key(_ k: String) -> String { prefix + k }
    private func save<T: Encodable>(_ v: T, _ k: String) {
        if let d = try? JSONEncoder().encode(v) { defaults.set(d, forKey: key(k)) }
    }
}
