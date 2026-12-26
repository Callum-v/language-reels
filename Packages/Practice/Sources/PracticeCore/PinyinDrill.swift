import Foundation

/// Per-syllable feedback for a typed answer.
public struct SyllableMark: Hashable, Codable, Sendable {
    public enum Status: String, Codable, Sendable { case correct, wrongTone, wrong, missing, extra }
    public var expected: Syllable?
    public var typed: Syllable?
    public var status: Status
}

public struct TypingResult: Hashable, Codable, Sendable {
    public var verdict: Verdict
    public var marks: [SyllableMark]
    /// Expected answer in tone marks, for display.
    public var expected: String
}

/// Type-the-pinyin drill. Accepts "ni3 hao3", "ni3hao3", "nǐ hǎo", "nv3" / "nü3", any case.
/// Neutral tone may be typed as 5, 0 or with no digit.
public struct PinyinDrill: Sendable {
    public var items: [PracticeItem]
    /// When false, missing/wrong tones still count as correct (beginner mode).
    public var requireTones: Bool

    public init(items: [PracticeItem], requireTones: Bool = true) {
        self.items = items
        self.requireTones = requireTones
    }

    public func questions(count: Int = 10, seed: UInt64 = UInt64.random(in: 0...UInt64.max)) -> [Question] {
        var rng = SeededRNG(seed: seed)
        let unique = Dictionary(items.map { ($0.hanzi, $0) }, uniquingKeysWith: { a, _ in a }).values.sorted { $0.hanzi < $1.hanzi }
        return Distractors.shuffled(unique, rng: &rng).prefix(count).enumerated().map { i, item in
            Question(id: "type-\(i)-\(item.hanzi)", kind: .typing, prompt: item.hanzi, hint: item.shortEnglish,
                     audio: item.hanzi, answer: item.pinyin, item: item,
                     reveal: "\(item.pinyin) · \(Pinyin.markedToNumbered(item.pinyin))")
        }
    }

    /// Grade free text against the expected pinyin.
    public func grade(_ typed: String, expected: String) -> TypingResult {
        Self.grade(typed, expected: expected, requireTones: requireTones)
    }

    public static func grade(_ typed: String, expected: String, requireTones: Bool = true) -> TypingResult {
        let exp = Pinyin.syllables(expected)
        // If the user typed no tone info at all, treat syllables as "tone unknown".
        let hasToneInfo = Pinyin.containsToneInfo(typed)
        let got = Pinyin.syllables(typed)
        var marks: [SyllableMark] = []
        var anyWrong = false, anyTone = false
        for i in 0..<max(exp.count, got.count) {
            let e = i < exp.count ? exp[i] : nil
            let g = i < got.count ? got[i] : nil
            let status: SyllableMark.Status
            switch (e, g) {
            case let (e?, g?):
                if e.base != g.base { status = .wrong }
                else if e.tone == g.tone { status = .correct }
                else if e.tone == .neutral && !hasToneInfo { status = .correct }
                else if !hasToneInfo && !requireTones { status = .correct }
                else { status = .wrongTone }
            case (_?, nil): status = .missing
            case (nil, _?): status = .extra
            default: continue
            }
            if status == .wrong || status == .missing || status == .extra { anyWrong = true }
            if status == .wrongTone { anyTone = true }
            marks.append(SyllableMark(expected: e, typed: g, status: status))
        }
        let verdict: Verdict
        if anyWrong { verdict = .wrong }
        else if anyTone { verdict = requireTones ? .almost : .correct }
        else { verdict = .correct }
        return TypingResult(verdict: verdict, marks: marks, expected: exp.map(\.marked).joined(separator: " "))
    }
}
