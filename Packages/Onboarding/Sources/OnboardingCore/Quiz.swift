import Foundation

/// Deterministic RNG so quizzes are reproducible in tests and previews.
public struct SeededGenerator: RandomNumberGenerator, Sendable {
    private var state: UInt64
    public init(seed: UInt64) { state = seed == 0 ? 0x9E3779B97F4A7C15 : seed }
    public mutating func next() -> UInt64 {
        // SplitMix64
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

/// "Hear it, pick the tone." The learner taps play (TTS of `spoken`) and picks one of four tones.
public struct ToneQuestion: Hashable, Sendable, Identifiable {
    public let id: Int
    /// Text for the speech synthesiser (hanzi gives the most natural TTS).
    public let spoken: String
    public let pinyin: String
    public let english: String
    public let answer: Tone
    public let choices: [Tone]

    public func isCorrect(_ tone: Tone) -> Bool { tone == answer }
}

/// "What does this mean?" for the starter deck.
public struct WordQuestion: Hashable, Sendable, Identifiable {
    public let id: Int
    public let word: StarterWord
    public let choices: [String]   // English options, one correct
    public var answer: String { word.english }
    public func isCorrect(_ choice: String) -> Bool { choice == answer }
}

public enum QuizBuilder {
    /// Single-syllable items, one per full tone at least, with a clear dictionary tone.
    static let toneBank: [(hanzi: String, pinyin: String, english: String)] = [
        ("妈", "mā", "mum"), ("麻", "má", "hemp"), ("马", "mǎ", "horse"), ("骂", "mà", "scold"),
        ("一", "yī", "one"), ("十", "shí", "ten"), ("五", "wǔ", "five"), ("二", "èr", "two"),
        ("三", "sān", "three"), ("来", "lái", "come"), ("好", "hǎo", "good"), ("是", "shì", "to be"),
        ("书", "shū", "book"), ("茶", "chá", "tea"), ("我", "wǒ", "I"), ("去", "qù", "go"),
    ]

    /// `count` tone questions; the first four are the "ma" set in random order (easiest).
    public static func toneQuestions(count: Int = 6, seed: UInt64 = 1) -> [ToneQuestion] {
        var rng = SeededGenerator(seed: seed)
        let ma = Array(toneBank.prefix(4)).shuffled(using: &rng)
        let rest = Array(toneBank.dropFirst(4)).shuffled(using: &rng)
        let items = Array((ma + rest).prefix(max(0, count)))
        return items.enumerated().map { i, item in
            ToneQuestion(id: i, spoken: item.hanzi, pinyin: item.pinyin, english: item.english,
                         answer: Pinyin.tone(of: item.pinyin), choices: Tone.full)
        }
    }

    /// One meaning question per word in `words`, each with `optionCount` English choices.
    public static func wordQuestions(for words: [StarterWord] = StarterDeck.words,
                                     optionCount: Int = 3, seed: UInt64 = 1) -> [WordQuestion] {
        var rng = SeededGenerator(seed: seed)
        let pool = StarterDeck.words.map(\.english)
        return words.shuffled(using: &rng).enumerated().map { i, word in
            let distractors = pool.filter { $0 != word.english }.shuffled(using: &rng).prefix(max(0, optionCount - 1))
            let choices = (Array(distractors) + [word.english]).shuffled(using: &rng)
            return WordQuestion(id: i, word: word, choices: choices)
        }
    }
}

/// Running score for a quiz. Value type so it is trivially testable.
public struct QuizScore: Codable, Hashable, Sendable {
    public private(set) var correct = 0
    public private(set) var answered = 0
    public private(set) var streak = 0
    public private(set) var bestStreak = 0

    public init() {}

    public mutating func record(correct isCorrect: Bool) {
        answered += 1
        if isCorrect {
            correct += 1; streak += 1; bestStreak = max(bestStreak, streak)
        } else {
            streak = 0
        }
    }

    public var fraction: Double { answered == 0 ? 0 : Double(correct) / Double(answered) }

    /// Encouraging verdict; beginners should never feel they failed onboarding.
    public var verdict: String {
        switch fraction {
        case 0.99...: "Perfect ear! 太棒了 (tài bàng le: amazing)"
        case 0.66..<0.99: "Great ear. Tones will feel natural soon."
        case 0.33..<0.66: "Nice start. The reels will train your ear fast."
        default: "Everyone starts here. A few days of reels and it clicks."
        }
    }
}
