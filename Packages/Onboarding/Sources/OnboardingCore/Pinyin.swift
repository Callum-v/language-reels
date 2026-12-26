import Foundation

/// Small, dependency-free pinyin helpers: read tones, strip marks, place marks correctly.
public enum Pinyin {
    private static let marked: [Character: (Character, Tone)] = {
        var map: [Character: (Character, Tone)] = [:]
        let table: [(Character, String)] = [
            ("a", "āáǎà"), ("e", "ēéěè"), ("i", "īíǐì"), ("o", "ōóǒò"), ("u", "ūúǔù"), ("ü", "ǖǘǚǜ"),
            ("A", "ĀÁǍÀ"), ("E", "ĒÉĚÈ"), ("I", "ĪÍǏÌ"), ("O", "ŌÓǑÒ"), ("U", "ŪÚǓÙ"), ("Ü", "ǕǗǙǛ"),
        ]
        for (base, forms) in table {
            for (i, ch) in forms.enumerated() { map[ch] = (base, Tone(rawValue: i + 1)!) }
        }
        return map
    }()

    private static let toned: [Character: [Character]] = [
        "a": Array("āáǎà"), "e": Array("ēéěè"), "i": Array("īíǐì"),
        "o": Array("ōóǒò"), "u": Array("ūúǔù"), "ü": Array("ǖǘǚǜ"),
    ]

    /// Tone of one syllable ("hǎo" → .third, "ma" → .neutral). Also reads trailing digits ("hao3").
    public static func tone(of syllable: String) -> Tone {
        let s = precomposed(syllable)
        if let last = s.last, let d = last.wholeNumberValue, (1...5).contains(d) {
            return Tone(rawValue: d)!
        }
        for ch in s { if let (_, t) = marked[ch] { return t } }
        return .neutral
    }

    /// Tones of each syllable in a multi-syllable string ("nǐ hǎo" → [.third, .third]).
    public static func tones(of text: String) -> [Tone] {
        syllables(of: text).map { tone(of: $0) }
    }

    /// Removes tone marks and digits: "lǜ" → "lü", "Nǐ" → "Ni", "hao3" → "hao".
    public static func stripTones(_ text: String) -> String {
        var out = ""
        for ch in precomposed(text) {
            if let (base, _) = marked[ch] { out.append(base) }
            else if let d = ch.wholeNumberValue, (1...5).contains(d) { continue }
            else { out.append(ch) }
        }
        return out
    }

    /// Puts the tone mark on the right vowel using the standard rules:
    /// a or e takes it; in "ou" the o takes it; otherwise the last vowel.
    /// Accepts "v" for "ü". `apply("hao", .third)` → "hǎo", `apply("gui", .fourth)` → "guì".
    public static func apply(_ tone: Tone, to plain: String) -> String {
        let base = stripTones(plain).replacingOccurrences(of: "v", with: "ü")
        guard tone != .neutral else { return base }
        let chars = Array(base)
        let lower = chars.map { Character($0.lowercased()) }
        let vowels: Set<Character> = ["a", "e", "i", "o", "u", "ü"]

        var index: Int?
        if let i = lower.firstIndex(where: { $0 == "a" || $0 == "e" }) {
            index = i
        } else if let i = lower.indices.first(where: { lower[$0] == "o" && $0 + 1 < lower.count && lower[$0 + 1] == "u" }) {
            index = i
        } else {
            index = lower.lastIndex(where: { vowels.contains($0) })
        }
        guard let i = index, let forms = toned[lower[i]] else { return base }
        var result = chars
        let markedChar = forms[tone.rawValue - 1]
        result[i] = chars[i].isUppercase ? Character(String(markedChar).uppercased()) : markedChar
        return String(result)
    }

    /// Splits on spaces, apostrophes and hyphens. Multi-syllable words written together
    /// ("xièxie") are split where a tone mark or digit ends a syllable only when spaced, so
    /// callers should store syllables space-separated ("xiè xie").
    public static func syllables(of text: String) -> [String] {
        text.split(whereSeparator: { $0 == " " || $0 == "'" || $0 == "’" || $0 == "-" }).map(String.init)
    }

    /// Normalise decomposed input ("a" + U+030C) to precomposed characters.
    private static func precomposed(_ s: String) -> String {
        s.precomposedStringWithCanonicalMapping
    }
}
