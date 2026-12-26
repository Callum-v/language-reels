import Foundation

/// Mandarin tones. `.neutral` is the light/fifth tone.
public enum Tone: Int, CaseIterable, Codable, Hashable, Sendable {
    case first = 1, second = 2, third = 3, fourth = 4, neutral = 5

    /// The four full tones (what the tone trainer asks about).
    public static let full: [Tone] = [.first, .second, .third, .fourth]

    public var name: String {
        switch self {
        case .first: return "1st · high"
        case .second: return "2nd · rising"
        case .third: return "3rd · dip"
        case .fourth: return "4th · falling"
        case .neutral: return "Neutral"
        }
    }

    public var shortName: String { self == .neutral ? "0" : String(rawValue) }

    /// Diacritic symbol shown on tone buttons.
    public var mark: String {
        switch self {
        case .first: return "ˉ"
        case .second: return "ˊ"
        case .third: return "ˇ"
        case .fourth: return "ˋ"
        case .neutral: return "·"
        }
    }

    /// Pitch contour on the 5-level Chao scale, for drawing a tone curve (values 1...5).
    public var contour: [Double] {
        switch self {
        case .first: return [5, 5]
        case .second: return [3, 5]
        case .third: return [2, 1, 4]
        case .fourth: return [5, 1]
        case .neutral: return [3, 3]
        }
    }
}

/// One pinyin syllable split into its toneless letters and tone.
public struct Syllable: Hashable, Codable, Sendable, CustomStringConvertible {
    /// Lowercase letters without tone marks; ü is kept as "ü".
    public var base: String
    public var tone: Tone

    public init(base: String, tone: Tone) {
        self.base = base.lowercased().replacingOccurrences(of: "v", with: "ü").replacingOccurrences(of: "u:", with: "ü")
        self.tone = tone
    }

    /// "ni3" style (ü written as "v", neutral written as 5).
    public var numbered: String { base.replacingOccurrences(of: "ü", with: "v") + String(tone.rawValue) }

    /// "nǐ" style with the tone mark on the correct vowel.
    public var marked: String { Pinyin.applyMark(base, tone: tone) }

    public var description: String { marked }
}

public enum Pinyin {
    private static let markTable: [Character: (Character, Tone)] = {
        var t: [Character: (Character, Tone)] = [:]
        let rows: [(Character, String)] = [
            ("a", "āáǎà"), ("e", "ēéěè"), ("i", "īíǐì"), ("o", "ōóǒò"), ("u", "ūúǔù"), ("ü", "ǖǘǚǜ"),
        ]
        for (base, marks) in rows {
            for (i, m) in marks.enumerated() { t[m] = (base, Tone(rawValue: i + 1)!) }
            let upper = Character(String(base).uppercased())
            for (i, m) in marks.uppercased().enumerated() { t[m] = (upper, Tone(rawValue: i + 1)!) }
        }
        return t
    }()

    /// Split pinyin text ("nǐ hǎo", "ni3 hao3", "nǐhǎo", "Zhōngguó") into syllables.
    /// Punctuation is dropped. Syllables without a mark or digit get `.neutral`.
    public static func syllables(_ text: String) -> [Syllable] {
        var out: [Syllable] = []
        for chunk in tokens(text) {
            for piece in segment(chunk) { out.append(parse(piece)) }
        }
        return out
    }

    /// Parse one syllable ("nǐ", "ni3", "lv4", "lü", "ma").
    public static func parse(_ raw: String) -> Syllable {
        var base = ""
        var tone: Tone = .neutral
        for ch in raw {
            if let (b, t) = markTable[ch] { base.append(b); tone = t }
            else if let d = ch.wholeNumberValue, (0...5).contains(d) { tone = d == 0 ? .neutral : Tone(rawValue: d)! }
            else if ch.isLetter || ch == ":" { base.append(ch) }
        }
        return Syllable(base: base, tone: tone)
    }

    /// True if the text has any tone mark or tone digit.
    public static func containsToneInfo(_ text: String) -> Bool {
        text.contains { markTable[$0] != nil || ($0.wholeNumberValue.map { (0...5).contains($0) } ?? false) }
    }

    /// Remove tone marks and digits: "nǐ hǎo" → "ni hao".
    public static func stripTones(_ text: String) -> String {
        syllables(text).map(\.base).joined(separator: " ")
    }

    /// "ni3 hao3" → "nǐ hǎo".
    public static func numberedToMarked(_ text: String) -> String {
        syllables(text).map(\.marked).joined(separator: " ")
    }

    /// "nǐ hǎo" → "ni3 hao3".
    public static func markedToNumbered(_ text: String) -> String {
        syllables(text).map(\.numbered).joined(separator: " ")
    }

    /// Standard placement: a/e take the mark; in "ou" the o does; otherwise the last vowel.
    static func applyMark(_ base: String, tone: Tone) -> String {
        guard tone != .neutral else { return base }
        let marks: [Character: String] = ["a": "āáǎà", "e": "ēéěè", "i": "īíǐì", "o": "ōóǒò", "u": "ūúǔù", "ü": "ǖǘǚǜ"]
        let chars = Array(base)
        var idx: Int?
        if let i = chars.firstIndex(where: { $0 == "a" || $0 == "e" }) { idx = i }
        else if let r = base.range(of: "ou") { idx = base.distance(from: base.startIndex, to: r.lowerBound) }
        else { idx = chars.lastIndex(where: { marks[$0] != nil }) }
        guard let i = idx, let row = marks[chars[i]] else { return base }
        var out = chars
        out[i] = Array(row)[tone.rawValue - 1]
        return String(out)
    }

    // MARK: - Tokenising

    /// Split on whitespace, apostrophes, hyphens and punctuation; keep letters, marks and digits.
    private static func tokens(_ text: String) -> [String] {
        var out: [String] = []
        var cur = ""
        for ch in text {
            if ch.isLetter || ch.isNumber || ch == ":" { cur.append(ch) }
            else if !cur.isEmpty { out.append(cur); cur = "" }
        }
        if !cur.isEmpty { out.append(cur) }
        return out
    }

    /// Split a run like "ni3hao3", "nǐhǎo" or "zhongguo" into syllables.
    private static func segment(_ chunk: String) -> [String] {
        // Digits end a syllable.
        if chunk.contains(where: { $0.isNumber }) {
            var out: [String] = []
            var cur = ""
            for ch in chunk {
                cur.append(ch)
                if ch.isNumber { out.append(cur); cur = "" }
            }
            if !cur.isEmpty { out.append(contentsOf: greedy(cur)) }
            return out
        }
        return greedy(chunk)
    }

    /// Greedy longest-match against the syllable inventory, using toneless letters.
    /// Falls back to the whole chunk if it cannot be split cleanly.
    private static func greedy(_ chunk: String) -> [String] {
        let chars = Array(chunk)
        let plain = chars.map { c -> Character in
            if let (b, _) = markTable[c] { return Character(b.lowercased()) }
            return Character(c.lowercased())
        }
        func normalized(_ s: ArraySlice<Character>) -> String {
            String(s).replacingOccurrences(of: "v", with: "ü").replacingOccurrences(of: "u:", with: "ü")
        }
        // Dynamic programming so "xian" vs "xi'an" style ambiguity prefers fewer syllables.
        let n = chars.count
        var best = [Int?](repeating: nil, count: n + 1)  // best[i] = min syllables for prefix i
        var back = [Int](repeating: -1, count: n + 1)
        best[0] = 0
        for i in 0..<n where best[i] != nil {
            for len in stride(from: min(6, n - i), through: 1, by: -1) {
                let piece = normalized(plain[i..<(i + len)])
                guard SyllableInventory.all.contains(piece) else { continue }
                // Do not leave a dangling consonant-start that should have been ours (e.g. "fangan").
                let cand = best[i]! + 1
                if best[i + len] == nil || cand < best[i + len]! { best[i + len] = cand; back[i + len] = i }
            }
        }
        guard best[n] != nil else { return [chunk] }
        var cuts: [Int] = []
        var j = n
        while j > 0 { cuts.append(j); j = back[j] }
        cuts.reverse()
        var out: [String] = []
        var start = 0
        for c in cuts { out.append(String(chars[start..<c])); start = c }
        return out
    }
}
