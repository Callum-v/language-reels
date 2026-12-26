import Foundation

// MARK: - Placement

/// "How much Chinese do you know?" Drives what the flow skips and where the feed starts.
public enum Placement: String, CaseIterable, Codable, Sendable, Identifiable {
    case zero, someWords, pinyin, conversational

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .zero: "Total beginner"
        case .someWords: "I know a few words"
        case .pinyin: "I can read pinyin"
        case .conversational: "I can hold a basic chat"
        }
    }

    public var subtitle: String {
        switch self {
        case .zero: "Never studied. Start from the very first sound."
        case .someWords: "Nǐ hǎo, xièxie… but tones are a mystery."
        case .pinyin: "I know the tones and spelling system."
        case .conversational: "HSK 2-3 or similar. Skip the basics."
        }
    }

    public var symbol: String {
        switch self {
        case .zero: "leaf.fill"
        case .someWords: "bubble.left.fill"
        case .pinyin: "textformat.abc"
        case .conversational: "bubble.left.and.bubble.right.fill"
        }
    }

    /// Whether the pinyin and tone primer runs by default (the user can still opt in or out).
    public var runsPrimer: Bool { self == .zero || self == .someWords }

    /// Highest clip `level` (manifest 1-6) to start the feed at.
    public var startingLevel: Int {
        switch self {
        case .zero, .someWords: 1
        case .pinyin: 2
        case .conversational: 3
        }
    }
}

// MARK: - Tone drills (go beyond "tap to hear")

/// Kinds of tone drill, mixed together in the drill step.
public enum DrillKind: String, Codable, Sendable, CaseIterable {
    /// Hear one syllable, pick its tone (1-4).
    case singleTone
    /// Hear two words that differ only by tone, pick which one you heard.
    case minimalPair
    /// Hear a two-syllable word, pick its tone pattern (e.g. 3+3).
    case tonePair
}

public struct DrillQuestion: Hashable, Sendable, Identifiable {
    public let id: Int
    public let kind: DrillKind
    /// What to feed the speech synthesiser.
    public let spoken: String
    public let pinyin: String
    public let english: String
    /// Choices as labels; `answerIndex` is the right one.
    public let choices: [DrillChoice]
    public let answerIndex: Int

    public func isCorrect(_ index: Int) -> Bool { index == answerIndex }
    public var answer: DrillChoice { choices[answerIndex] }

    public var prompt: String {
        switch kind {
        case .singleTone: "Which tone do you hear?"
        case .minimalPair: "Which word did you hear?"
        case .tonePair: "Which tone pattern is it?"
        }
    }
}

public struct DrillChoice: Hashable, Sendable {
    /// Main label: a pinyin word ("mǎi") or tone pattern ("3 + 3").
    public let label: String
    /// Secondary label: meaning or tone nickname.
    public let detail: String
    /// Tones for colouring / contour drawing.
    public let tones: [Tone]
    /// Optional audio for this choice (minimal pairs let you replay both after answering).
    public let spoken: String?
}

public enum DrillBuilder {
    struct MinimalPair { let a: (String, String, String); let b: (String, String, String) } // (hanzi, pinyin, english)

    static let minimalPairs: [MinimalPair] = [
        MinimalPair(a: ("买", "mǎi", "buy"), b: ("卖", "mài", "sell")),
        MinimalPair(a: ("汤", "tāng", "soup"), b: ("糖", "táng", "sugar")),
        MinimalPair(a: ("问", "wèn", "ask"), b: ("吻", "wěn", "kiss")),
        MinimalPair(a: ("水饺", "shuǐ jiǎo", "dumplings"), b: ("睡觉", "shuì jiào", "to sleep")),
        MinimalPair(a: ("妈", "mā", "mum"), b: ("马", "mǎ", "horse")),
        MinimalPair(a: ("书", "shū", "book"), b: ("树", "shù", "tree")),
    ]

    /// Two-syllable words covering common tone patterns. Tones are as spoken (3+3 sandhi applied).
    static let tonePairWords: [(hanzi: String, pinyin: String, english: String, spoken: [Tone])] = [
        ("你好", "nǐ hǎo", "hello", [.second, .third]),
        ("中国", "zhōng guó", "China", [.first, .second]),
        ("谢谢", "xiè xie", "thanks", [.fourth, .neutral]),
        ("再见", "zài jiàn", "goodbye", [.fourth, .fourth]),
        ("咖啡", "kā fēi", "coffee", [.first, .first]),
        ("朋友", "péng you", "friend", [.second, .neutral]),
        ("老师", "lǎo shī", "teacher", [.third, .first]),
        ("北京", "běi jīng", "Beijing", [.third, .first]),
        ("学生", "xué sheng", "student", [.second, .neutral]),
        ("电视", "diàn shì", "TV", [.fourth, .fourth]),
        ("米饭", "mǐ fàn", "rice", [.third, .fourth]),
        ("没有", "méi yǒu", "don't have", [.second, .third]),
    ]

    static func patternLabel(_ tones: [Tone]) -> String {
        tones.map { $0 == .neutral ? "·" : String($0.number) }.joined(separator: " + ")
    }

    /// A mixed drill: starts with single tones, then minimal pairs, then tone pairs.
    public static func mixedDrill(single: Int = 4, pairs: Int = 3, patterns: Int = 3, seed: UInt64 = 7) -> [DrillQuestion] {
        var rng = SeededGenerator(seed: seed)
        var out: [DrillQuestion] = []

        for q in QuizBuilder.toneQuestions(count: single, seed: seed) {
            let choices = Tone.full.map { DrillChoice(label: Pinyin.apply($0, to: q.pinyin), detail: $0.nickname, tones: [$0], spoken: nil) }
            out.append(DrillQuestion(id: out.count, kind: .singleTone, spoken: q.spoken, pinyin: q.pinyin,
                                     english: q.english, choices: choices, answerIndex: q.answer.number - 1))
        }

        for pair in minimalPairs.shuffled(using: &rng).prefix(max(0, pairs)) {
            let heard = Bool.random(using: &rng) ? pair.a : pair.b
            var options = [pair.a, pair.b]
            if Bool.random(using: &rng) { options.reverse() }
            let choices = options.map { DrillChoice(label: $0.1, detail: $0.2, tones: Pinyin.tones(of: $0.1), spoken: $0.0) }
            let answer = options.firstIndex { $0.1 == heard.1 }!
            out.append(DrillQuestion(id: out.count, kind: .minimalPair, spoken: heard.0, pinyin: heard.1,
                                     english: heard.2, choices: choices, answerIndex: answer))
        }

        let words = tonePairWords.shuffled(using: &rng).prefix(max(0, patterns))
        let allPatterns = Array(Set(tonePairWords.map(\.spoken))).sorted { patternLabel($0) < patternLabel($1) }
        for w in words {
            let distractors = allPatterns.filter { $0 != w.spoken }.shuffled(using: &rng).prefix(3)
            var patterns = Array(distractors) + [w.spoken]
            patterns.shuffle(using: &rng)
            let choices = patterns.map { DrillChoice(label: patternLabel($0), detail: $0.map(\.nickname).joined(separator: " → "), tones: $0, spoken: nil) }
            let answer = patterns.firstIndex(of: w.spoken)!
            out.append(DrillQuestion(id: out.count, kind: .tonePair, spoken: w.hanzi, pinyin: w.pinyin,
                                     english: w.english, choices: choices, answerIndex: answer))
        }
        return out
    }
}

// MARK: - First reel

/// What the recommender needs from a clip (map the app's Clip into this).
public struct ClipCandidate: Hashable, Sendable {
    public let id: String
    public let title: String
    public let level: Int?
    public let duration: Double
    /// Distinct non-punctuation hanzi tokens in the clip.
    public let words: [String]

    public init(id: String, title: String, level: Int?, duration: Double, words: [String]) {
        self.id = id; self.title = title; self.level = level; self.duration = duration; self.words = words
    }
}

public struct FirstReelPick: Hashable, Sendable {
    public let clip: ClipCandidate
    /// Starter words the learner will spot in this clip (in clip order).
    public let familiarWords: [String]
    public var coverage: Double {
        clip.words.isEmpty ? 0 : Double(familiarWords.count) / Double(Set(clip.words).count)
    }
}

public enum FirstReelRecommender {
    /// Picks the best first reel: within the placement's level, most starter words, then shortest.
    /// Single characters inside a longer known word also count ("你" when "你好" is known).
    public static func pick(from clips: [ClipCandidate], known: [String], placement: Placement = .zero) -> FirstReelPick? {
        guard !clips.isEmpty else { return nil }
        let knownSet = Set(known)
        let knownChars = Set(known.flatMap { $0.map(String.init) })

        func familiar(_ c: ClipCandidate) -> [String] {
            var seen = Set<String>()
            return c.words.filter { w in
                guard !seen.contains(w) else { return false }
                let hit = knownSet.contains(w) || (w.count == 1 && knownChars.contains(w))
                if hit { seen.insert(w) }
                return hit
            }
        }

        let maxLevel = placement.startingLevel
        let eligible = clips.filter { ($0.level ?? 1) <= maxLevel }
        let pool = eligible.isEmpty ? clips : eligible
        let best = pool.max { a, b in
            let fa = familiar(a).count, fb = familiar(b).count
            if fa != fb { return fa < fb }
            if (a.level ?? 1) != (b.level ?? 1) { return (a.level ?? 1) > (b.level ?? 1) }
            return a.duration > b.duration
        }!
        return FirstReelPick(clip: best, familiarWords: familiar(best))
    }
}
