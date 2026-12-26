import Foundation

/// The four Mandarin tones plus the neutral tone.
public enum Tone: Int, CaseIterable, Codable, Sendable, Identifiable {
    case first = 1, second = 2, third = 3, fourth = 4, neutral = 5

    public var id: Int { rawValue }

    /// The four "full" tones (what the quiz asks about).
    public static let full: [Tone] = [.first, .second, .third, .fourth]

    public var number: Int { rawValue }

    public var name: String {
        switch self {
        case .first: "First tone"
        case .second: "Second tone"
        case .third: "Third tone"
        case .fourth: "Fourth tone"
        case .neutral: "Neutral tone"
        }
    }

    /// One-word nickname that sticks for beginners.
    public var nickname: String {
        switch self {
        case .first: "High & flat"
        case .second: "Rising"
        case .third: "Dip"
        case .fourth: "Falling"
        case .neutral: "Light"
        }
    }

    /// Plain-English description of how to say it.
    public var howTo: String {
        switch self {
        case .first: "Hold one high, steady note, like singing \"laaa\" at the top of your range."
        case .second: "Rise from middle to high, like asking \"what?\" in surprise."
        case .third: "Dip low and come back up a little, like a doubtful \"well…\". In fast speech it often just stays low."
        case .fourth: "Drop sharply from high to low, like a firm \"No!\""
        case .neutral: "Short and soft with no effort, like the \"a\" in \"sofa\". Shown with no mark."
        }
    }

    /// The diacritic shown over the vowel (empty for neutral).
    public var mark: String {
        switch self {
        case .first: "\u{0304}"   // macron  ā
        case .second: "\u{0301}"  // acute   á
        case .third: "\u{030C}"   // caron   ǎ
        case .fourth: "\u{0300}"  // grave   à
        case .neutral: ""
        }
    }

    /// Symbol for a tone chip: ˉ ˊ ˇ ˋ ·
    public var symbol: String {
        switch self {
        case .first: "ˉ"
        case .second: "ˊ"
        case .third: "ˇ"
        case .fourth: "ˋ"
        case .neutral: "·"
        }
    }

    /// Chao tone letters (1 = lowest pitch, 5 = highest). Neutral is drawn as a short mid dot.
    public var chaoContour: [Int] {
        switch self {
        case .first: [5, 5]
        case .second: [3, 5]
        case .third: [2, 1, 4]
        case .fourth: [5, 1]
        case .neutral: [3]
        }
    }

    /// Normalised pitch curve for drawing: x and y in 0...1 (y = 1 is highest pitch).
    public var curve: [PitchPoint] {
        let c = chaoContour
        guard c.count > 1 else { return [PitchPoint(x: 0.4, y: 0.5), PitchPoint(x: 0.6, y: 0.5)] }
        return c.enumerated().map { i, level in
            PitchPoint(x: Double(i) / Double(c.count - 1), y: Double(level - 1) / 4.0)
        }
    }

    /// The classic "ma" set, which shows that tone changes meaning.
    public var maExample: (pinyin: String, hanzi: String, english: String) {
        switch self {
        case .first: ("mā", "妈", "mum")
        case .second: ("má", "麻", "hemp / numb")
        case .third: ("mǎ", "马", "horse")
        case .fourth: ("mà", "骂", "to scold")
        case .neutral: ("ma", "吗", "question word (…?)")
        }
    }
}

public struct PitchPoint: Hashable, Sendable {
    public var x: Double
    public var y: Double
    public init(x: Double, y: Double) { self.x = x; self.y = y }
}
