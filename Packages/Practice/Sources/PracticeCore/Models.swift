import Foundation

/// Deterministic RNG (SplitMix64) so quizzes are reproducible in tests and previews.
public struct SeededRNG: RandomNumberGenerator, Sendable {
    private var state: UInt64
    public init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// A word the user can practise. The app maps its `Card` (or a clip `Word`) to this.
public struct PracticeItem: Hashable, Codable, Identifiable, Sendable {
    public var id: String { hanzi }
    public var hanzi: String
    public var pinyin: String
    public var english: String
    /// Optional example sentence the word appears in.
    public var sentence: String?
    public var sentenceEnglish: String?
    public var hsk: Int?

    public init(hanzi: String, pinyin: String, english: String,
                sentence: String? = nil, sentenceEnglish: String? = nil, hsk: Int? = nil) {
        self.hanzi = hanzi
        self.pinyin = pinyin
        self.english = english
        self.sentence = sentence
        self.sentenceEnglish = sentenceEnglish
        self.hsk = hsk
    }

    /// First sense only ("good; well" → "good"), for compact answer buttons.
    public var shortEnglish: String {
        let first = english.split(whereSeparator: { $0 == ";" || $0 == "/" }).first.map(String.init) ?? english
        return first.trimmingCharacters(in: .whitespaces)
    }

    public var syllables: [Syllable] { Pinyin.syllables(pinyin) }
}

/// The practice modes, for the hub and for analytics/incentive events.
public enum PracticeMode: String, CaseIterable, Codable, Sendable, Identifiable {
    case tones, listening, pinyinTyping, clipQuiz
    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .tones: return "Tone Trainer"
        case .listening: return "Listening"
        case .pinyinTyping: return "Pinyin Typing"
        case .clipQuiz: return "Clip Quiz"
        }
    }

    public var subtitle: String {
        switch self {
        case .tones: return "Hear a syllable, pick its tone"
        case .listening: return "Hear a saved word, pick its meaning"
        case .pinyinTyping: return "Type the pinyin with tone numbers"
        case .clipQuiz: return "Test words from a reel you watched"
        }
    }

    /// SF Symbol name.
    public var symbol: String {
        switch self {
        case .tones: return "waveform.path"
        case .listening: return "ear.fill"
        case .pinyinTyping: return "keyboard.fill"
        case .clipQuiz: return "play.rectangle.on.rectangle.fill"
        }
    }

    /// Minimum saved words the mode needs (0 = always available).
    public var minimumItems: Int {
        switch self {
        case .tones: return 0
        case .listening: return 4
        case .pinyinTyping: return 1
        case .clipQuiz: return 2
        }
    }
}

/// A multiple-choice option.
public struct Choice: Hashable, Codable, Sendable, Identifiable {
    public var id: String
    public var label: String
    public var detail: String?
    public init(id: String, label: String, detail: String? = nil) {
        self.id = id
        self.label = label
        self.detail = detail
    }
}

/// What the user gets asked. One type covers all modes so the UI and session can be shared.
public struct Question: Hashable, Codable, Sendable, Identifiable {
    public enum Kind: String, Codable, Sendable {
        /// Play `audio`, choose a tone (choices are "1"..."4").
        case tone
        /// Play `audio`, choose the meaning or the hanzi.
        case listening
        /// Show `prompt`, the user types pinyin. `answer` is the expected pinyin.
        case typing
        /// Show a sentence with the word blanked, choose the word.
        case cloze
        /// Show hanzi, choose the meaning.
        case meaning
    }

    public var id: String
    public var kind: Kind
    /// Main text shown (hanzi, a cloze sentence, or empty for audio-only).
    public var prompt: String
    /// Secondary text (English hint, sentence translation).
    public var hint: String?
    /// Text to speak with zh-CN TTS. Nil when nothing should play.
    public var audio: String?
    public var choices: [Choice]
    /// Choice id for multiple choice; expected pinyin for typing.
    public var answer: String
    /// The item this tests, for "add to deck" and for reporting weak words.
    public var item: PracticeItem?
    /// Shown after answering: e.g. "mā · 1st · high".
    public var reveal: String?

    public init(id: String, kind: Kind, prompt: String, hint: String? = nil, audio: String? = nil,
                choices: [Choice] = [], answer: String, item: PracticeItem? = nil, reveal: String? = nil) {
        self.id = id
        self.kind = kind
        self.prompt = prompt
        self.hint = hint
        self.audio = audio
        self.choices = choices
        self.answer = answer
        self.item = item
        self.reveal = reveal
    }
}

/// Outcome of one answer.
public enum Verdict: String, Codable, Sendable {
    case correct
    /// Typing only: right letters, one or more tones wrong.
    case almost
    case wrong

    public var isCorrect: Bool { self == .correct }
}
