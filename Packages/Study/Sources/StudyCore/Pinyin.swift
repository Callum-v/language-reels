import Foundation

/// One piece of a pinyin string: a syllable (with tone 1-5) or a run of
/// non-letters such as spaces and punctuation (`tone == nil`).
public struct PinyinSegment: Hashable, Sendable {
    public var text: String
    /// 1-4 for marked tones, 5 for neutral, nil for spaces/punctuation.
    public var tone: Int?

    public init(text: String, tone: Int?) {
        self.text = text
        self.tone = tone
    }
}

/// Lightweight tone-mark pinyin splitter (heuristic, no dictionary).
/// Good enough to colour syllables by tone: "xuésheng" -> "xué" (2) + "sheng" (5).
public enum Pinyin {
    private static let toneMap: [Character: Int] = {
        var m: [Character: Int] = [:]
        let rows: [(Int, String)] = [
            (1, "āēīōūǖĀĒĪŌŪǕ"), (2, "áéíóúǘÁÉÍÓÚǗ"), (3, "ǎěǐǒǔǚǍĚǏǑǓǙ"), (4, "àèìòùǜÀÈÌÒÙǛ"),
        ]
        for (t, chars) in rows { for c in chars { m[c] = t } }
        return m
    }()

    private static let plainVowels: Set<Character> = ["a", "e", "i", "o", "u", "ü", "v", "A", "E", "I", "O", "U", "Ü", "V"]

    static func isVowel(_ c: Character) -> Bool { plainVowels.contains(c) || toneMap[c] != nil }

    static func isLetter(_ c: Character) -> Bool {
        if isVowel(c) { return true }
        guard let a = c.asciiValue else { return false }
        return (a >= 65 && a <= 90) || (a >= 97 && a <= 122)
    }

    /// Tone (1-5) of a single syllable: the first tone mark found, else 5.
    public static func tone(of syllable: some StringProtocol) -> Int {
        for c in syllable { if let t = toneMap[c] { return t } }
        return 5
    }

    /// Splits tone-marked pinyin into syllables and separators.
    public static func segments(_ pinyin: String) -> [PinyinSegment] {
        let chars = Array(pinyin)
        let n = chars.count
        var out: [PinyinSegment] = []
        var i = 0

        func lower(_ k: Int) -> Character? { k < n ? Character(chars[k].lowercased()) : nil }
        func vowelAt(_ k: Int) -> Bool { k < n && isVowel(chars[k]) }

        while i < n {
            if !isLetter(chars[i]) {
                var j = i
                while j < n && !isLetter(chars[j]) { j += 1 }
                out.append(PinyinSegment(text: String(chars[i..<j]), tone: nil))
                i = j
                continue
            }
            var j = i
            // Initial: zh/ch/sh or a single consonant.
            if let a = lower(j), let b = lower(j + 1), b == "h", a == "z" || a == "c" || a == "s" {
                j += 2
            } else if !isVowel(chars[j]) {
                j += 1
            }
            let vowelStart = j
            while vowelAt(j) { j += 1 }
            if j == vowelStart {
                // No vowel (e.g. "hm", "ng"): take the consonant run as one neutral piece.
                while j < n && isLetter(chars[j]) && !isVowel(chars[j]) { j += 1 }
            } else if let c = lower(j) {
                // Final: -ng / -n unless the consonant starts the next syllable, or erhua -r.
                if c == "n" {
                    if lower(j + 1) == "g" && !vowelAt(j + 2) { j += 2 }
                    else if !vowelAt(j + 1) { j += 1 }
                } else if c == "r" && !vowelAt(j + 1) {
                    j += 1
                }
            }
            let syllable = String(chars[i..<j])
            out.append(PinyinSegment(text: syllable, tone: tone(of: syllable)))
            i = j
        }
        return out
    }
}
