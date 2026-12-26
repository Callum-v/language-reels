import Foundation

/// One HSK word from the bundled list (HSK 3.1 levels 1-3, CC-CEDICT pinyin + gloss).
public struct HSKWord: Codable, Hashable, Identifiable, Sendable {
    public var id: String { hanzi }
    public var hanzi: String
    public var pinyin: String
    public var english: String
    public var level: Int
    public var frequencyRank: Int?

    public init(hanzi: String, pinyin: String, english: String, level: Int, frequencyRank: Int? = nil) {
        self.hanzi = hanzi; self.pinyin = pinyin; self.english = english
        self.level = level; self.frequencyRank = frequencyRank
    }
}

public enum HSKWordList {
    private struct Raw: Decodable {
        struct W: Decodable { let h: String; let p: String; let e: String; let l: Int; let r: Int? }
        let words: [W]
    }

    /// The bundled list, ordered by level then frequency (most common first).
    public static let bundled: [HSKWord] = load(from: Bundle.module.url(forResource: "hsk_words", withExtension: "json"))

    public static func load(from url: URL?) -> [HSKWord] {
        guard let url, let data = try? Data(contentsOf: url),
              let raw = try? JSONDecoder().decode(Raw.self, from: data) else { return [] }
        return raw.words.map { HSKWord(hanzi: $0.h, pinyin: $0.p, english: $0.e, level: $0.l, frequencyRank: $0.r) }
    }
}

/// Picks a deterministic word of the day: the same word all day on every launch,
/// drawn from the next unknown words in the learner's path (lowest level, most frequent first).
public struct WordOfTheDayPicker: Sendable {
    /// How many upcoming unknown words the daily pick rotates through.
    public var window: Int
    public var calendar: Calendar

    public init(window: Int = 24, calendar: Calendar = .current) {
        self.window = max(1, window)
        self.calendar = calendar
    }

    /// Days since 2000-01-01 in `calendar`'s time zone: changes at local midnight.
    public func dayNumber(for date: Date) -> Int {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        let local = utc.date(from: c) ?? date
        let epoch = utc.date(from: DateComponents(year: 2000, month: 1, day: 1))!
        return utc.dateComponents([.day], from: epoch, to: local).day ?? 0
    }

    /// - Parameters:
    ///   - words: candidate list in learning order (e.g. `HSKWordList.bundled`).
    ///   - known: hanzi already in the deck; skipped. If every word is known, picks from the whole list.
    ///   - maxLevel: optional ceiling on HSK level.
    public func pick(for date: Date, from words: [HSKWord], known: Set<String> = [], maxLevel: Int? = nil) -> HSKWord? {
        let pool = words.filter { maxLevel == nil || $0.level <= maxLevel! }
        guard !pool.isEmpty else { return nil }
        let unknown = pool.filter { !known.contains($0.hanzi) }
        let candidates = Array((unknown.isEmpty ? pool : unknown).prefix(window))
        var rng = SplitMix64(seed: UInt64(bitPattern: Int64(dayNumber(for: date))) &* 0x9E37_79B9_7F4A_7C15)
        return candidates[Int(rng.next() % UInt64(candidates.count))]
    }
}

/// Small deterministic PRNG (same output on every platform, unlike `Hasher`).
public struct SplitMix64: RandomNumberGenerator, Sendable {
    private var state: UInt64
    public init(seed: UInt64) { state = seed }
    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
