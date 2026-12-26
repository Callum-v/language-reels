import Foundation

/// What the playlist needs to know about a clip. The app maps its manifest `Clip` to this
/// (non-punctuation word hanzi, in order, across all segments).
public struct PlaylistClip: Hashable, Identifiable, Sendable {
    public var id: String
    public var title: String
    public var titleZh: String?
    public var level: Int?
    public var duration: Double
    public var tokens: [String]

    public init(id: String, title: String, titleZh: String? = nil, level: Int? = nil, duration: Double = 0, tokens: [String]) {
        self.id = id; self.title = title; self.titleZh = titleZh; self.level = level
        self.duration = duration; self.tokens = tokens
    }
}

/// How comprehensible a clip is for this learner right now.
public enum ComprehensionBand: Int, Comparable, CaseIterable, Sendable {
    /// Coverage in the target zone: a few new words in mostly familiar speech (i+1).
    case sweetSpot = 0
    /// Below the zone but within reach: watch with subtitles, mine words.
    case stretch = 1
    /// Almost everything known: good for review and confidence.
    case easy = 2
    /// Mostly unknown words for now.
    case tooHard = 3

    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }

    public var title: String {
        switch self {
        case .sweetSpot: "Sweet spot"
        case .stretch: "Stretch"
        case .easy: "Easy win"
        case .tooHard: "Challenge"
        }
    }
}

public struct ComprehensionScore: Hashable, Identifiable, Sendable {
    public var id: String { clip.id }
    public var clip: PlaylistClip
    public var totalTokens: Int
    /// Known tokens, with "learning" tokens counted at `learningWeight`.
    public var knownTokens: Double
    /// Fraction of running words understood, 0...1. Empty clips score 1.
    public var coverage: Double
    /// Distinct unknown words, most frequent in the clip first: "learn these to unlock this clip".
    public var unknownWords: [String]
    public var band: ComprehensionBand

    public var percent: Int { Int((coverage * 100).rounded()) }
}

/// Orders clips by comprehensible input: clips the learner understands ~90-98% of come first.
public struct ComprehensibleInputRanker: Sendable {
    /// Coverage at or above this is `.sweetSpot` (unless also >= `easyAbove`).
    public var sweetSpotFrom: Double
    /// Coverage at or above this is `.easy`.
    public var easyAbove: Double
    /// Coverage at or above this (and below the sweet spot) is `.stretch`; below is `.tooHard`.
    public var stretchFrom: Double
    /// Where inside the sweet spot to aim (closest first).
    public var target: Double
    /// Credit for a word that is in the deck but not yet mature.
    public var learningWeight: Double

    public init(sweetSpotFrom: Double = 0.85, easyAbove: Double = 0.99, stretchFrom: Double = 0.6,
                target: Double = 0.95, learningWeight: Double = 0.5) {
        self.sweetSpotFrom = sweetSpotFrom; self.easyAbove = easyAbove; self.stretchFrom = stretchFrom
        self.target = target; self.learningWeight = learningWeight
    }

    /// Tokens with no Han characters (numbers, Latin names) count as understood.
    static func isFree(_ token: String) -> Bool {
        !token.unicodeScalars.contains { (0x3400...0x9FFF).contains($0.value) || (0x20000...0x2FFFF).contains($0.value) }
    }

    public func score(_ clip: PlaylistClip, known: Set<String>, learning: Set<String> = []) -> ComprehensionScore {
        var knownTokens = 0.0
        var counts: [String: Int] = [:]
        var order: [String] = []
        for t in clip.tokens {
            if known.contains(t) || Self.isFree(t) { knownTokens += 1; continue }
            if learning.contains(t) { knownTokens += learningWeight; continue }
            if counts[t] == nil { order.append(t) }
            counts[t, default: 0] += 1
        }
        let total = clip.tokens.count
        let coverage = total == 0 ? 1 : knownTokens / Double(total)
        let unknown = order.enumerated()
            .sorted { (counts[$0.element]!, -$0.offset) > (counts[$1.element]!, -$1.offset) }
            .map(\.element)
        return ComprehensionScore(clip: clip, totalTokens: total, knownTokens: knownTokens,
                                  coverage: coverage, unknownWords: unknown, band: band(for: coverage))
    }

    public func band(for coverage: Double) -> ComprehensionBand {
        if coverage >= easyAbove { return .easy }
        if coverage >= sweetSpotFrom { return .sweetSpot }
        if coverage >= stretchFrom { return .stretch }
        return .tooHard
    }

    /// Playlist order: sweet spot (closest to `target` first), then stretch (easiest first),
    /// then easy wins (least easy first), then challenges (easiest first). Ties: fewer new words, lower level, id.
    /// Clips in `watched` go after unwatched clips of the same band.
    public func rank(_ clips: [PlaylistClip], known: Set<String>, learning: Set<String> = [],
                     watched: Set<String> = []) -> [ComprehensionScore] {
        clips.map { score($0, known: known, learning: learning) }.sorted { a, b in
            if a.band != b.band { return a.band < b.band }
            let aw = watched.contains(a.id), bw = watched.contains(b.id)
            if aw != bw { return !aw }
            let ka = key(a), kb = key(b)
            if ka != kb { return ka < kb }
            if a.unknownWords.count != b.unknownWords.count { return a.unknownWords.count < b.unknownWords.count }
            if (a.clip.level ?? 99) != (b.clip.level ?? 99) { return (a.clip.level ?? 99) < (b.clip.level ?? 99) }
            return a.id < b.id
        }
    }

    private func key(_ s: ComprehensionScore) -> Double {
        switch s.band {
        case .sweetSpot: abs(s.coverage - target)
        case .stretch, .tooHard: -s.coverage
        case .easy: s.coverage
        }
    }

    /// The words that would lift the most clips into the sweet spot if learned, best first.
    /// Counts, for each unknown word, the clips below the sweet spot that contain it, weighted by how close they are.
    public func unlockWords(_ scores: [ComprehensionScore], limit: Int = 10) -> [String] {
        var value: [String: Double] = [:]
        for s in scores where s.band == .stretch || s.band == .tooHard {
            for w in s.unknownWords { value[w, default: 0] += s.coverage + 0.1 }
        }
        return value.sorted { ($0.value, $1.key) > ($1.value, $0.key) }.prefix(limit).map(\.key)
    }
}
