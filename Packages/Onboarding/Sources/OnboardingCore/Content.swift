import Foundation

// MARK: - Why the learner is here

public enum Motivation: String, CaseIterable, Codable, Sendable, Identifiable {
    case travel, media, work, people, brain, curious

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .travel: "Travel"
        case .media: "Shows, music & games"
        case .work: "Work & career"
        case .people: "Family & friends"
        case .brain: "Keep my brain sharp"
        case .curious: "Just curious"
        }
    }

    /// SF Symbol name.
    public var symbol: String {
        switch self {
        case .travel: "airplane"
        case .media: "play.tv.fill"
        case .work: "briefcase.fill"
        case .people: "heart.fill"
        case .brain: "brain.head.profile"
        case .curious: "sparkles"
        }
    }

    /// Short line shown after picking, so the choice feels heard.
    public var reply: String {
        switch self {
        case .travel: "We'll get you ordering food and asking directions fast."
        case .media: "Real clips are the best teacher. You're in the right app."
        case .work: "Mandarin is a serious edge. Let's build it daily."
        case .people: "Nothing beats talking to people you care about in their language."
        case .brain: "New sounds, new characters: a full workout for your brain."
        case .curious: "Curiosity is the best fuel there is. Let's go."
        }
    }
}

// MARK: - Daily goal (XP values match IncentivesCore's goal presets)

public enum DailyGoal: String, CaseIterable, Codable, Sendable, Identifiable {
    case casual, regular, serious, intense

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .casual: "Casual"
        case .regular: "Regular"
        case .serious: "Serious"
        case .intense: "Intense"
        }
    }

    public var minutes: Int {
        switch self {
        case .casual: 5
        case .regular: 10
        case .serious: 15
        case .intense: 20
        }
    }

    /// Daily XP target, same presets as the Incentives package (20/50/100/150).
    public var xp: Int {
        switch self {
        case .casual: 20
        case .regular: 50
        case .serious: 100
        case .intense: 150
        }
    }

    public var subtitle: String {
        switch self {
        case .casual: "A reel or two with your coffee"
        case .regular: "Steady progress, most popular"
        case .serious: "Noticeable gains every week"
        case .intense: "Fast track to your first conversations"
        }
    }

    /// Rough words per month at this pace (≈ 1 new word per 2 minutes, 30 days), for motivation copy.
    public var wordsPerMonthEstimate: Int { minutes * 15 }

    public static let recommended: DailyGoal = .regular
}

// MARK: - Starter deck

public struct StarterWord: Codable, Hashable, Sendable, Identifiable {
    public var id: String { hanzi }
    public let hanzi: String
    /// Space-separated syllables with tone marks ("nǐ hǎo").
    public let pinyin: String
    public let english: String
    /// How the word is actually said when it differs from the dictionary tones (tone sandhi).
    public let spokenNote: String?
    /// Memory hook for a total beginner.
    public let hook: String
    public let category: Category
    public let hsk: Int

    public enum Category: String, Codable, Sendable, CaseIterable {
        case greetings, numbers
        public var title: String { self == .greetings ? "Greetings" : "Numbers" }
    }

    public init(hanzi: String, pinyin: String, english: String, spokenNote: String? = nil,
                hook: String, category: Category, hsk: Int = 1) {
        self.hanzi = hanzi; self.pinyin = pinyin; self.english = english
        self.spokenNote = spokenNote; self.hook = hook; self.category = category; self.hsk = hsk
    }

    public var tones: [Tone] { Pinyin.tones(of: pinyin) }
    /// Pinyin without spaces, as most dictionaries and the app's Card store it ("nǐhǎo").
    public var pinyinJoined: String { pinyin.replacingOccurrences(of: " ", with: "") }
}

public enum StarterDeck {
    /// Ten high-frequency words: five greetings, five numbers. Together they cover all five tones.
    public static let words: [StarterWord] = [
        StarterWord(hanzi: "你好", pinyin: "nǐ hǎo", english: "hello",
                    spokenNote: "Two third tones in a row: the first rises, so it sounds like ní hǎo.",
                    hook: "你 = you, 好 = good. \"You good?\" is how you say hi.", category: .greetings),
        StarterWord(hanzi: "谢谢", pinyin: "xiè xie", english: "thank you",
                    hook: "Sounds like \"shyeh-shyeh\". One firm drop, then a light echo.", category: .greetings),
        StarterWord(hanzi: "再见", pinyin: "zài jiàn", english: "goodbye",
                    hook: "Literally \"again see\": see you again. Two falling tones.", category: .greetings),
        StarterWord(hanzi: "对不起", pinyin: "duì bu qǐ", english: "sorry",
                    hook: "Drop, light, dip: \"dway-boo-chee\".", category: .greetings, hsk: 1),
        StarterWord(hanzi: "不客气", pinyin: "bú kè qi", english: "you're welcome",
                    spokenNote: "不 is bù on its own but becomes bú before a fourth tone.",
                    hook: "\"No need to be polite.\" The reply to 谢谢.", category: .greetings),
        StarterWord(hanzi: "一", pinyin: "yī", english: "one",
                    hook: "One stroke for one. High and flat.", category: .numbers),
        StarterWord(hanzi: "二", pinyin: "èr", english: "two",
                    hook: "Two strokes for two. Sounds like a firm \"ar!\"", category: .numbers),
        StarterWord(hanzi: "三", pinyin: "sān", english: "three",
                    hook: "Three strokes for three. High and flat like \"sahn\".", category: .numbers),
        StarterWord(hanzi: "五", pinyin: "wǔ", english: "five",
                    hook: "Dip down and up: \"woo?\"", category: .numbers),
        StarterWord(hanzi: "十", pinyin: "shí", english: "ten",
                    hook: "A cross: ten in Roman numerals is an X, turned. Rising like \"sure?\"", category: .numbers),
    ]

    public static func words(in category: StarterWord.Category) -> [StarterWord] {
        words.filter { $0.category == category }
    }
}

// MARK: - Pinyin primer: the sounds English speakers get wrong

public struct PrimerSound: Hashable, Sendable, Identifiable {
    public var id: String { letters }
    public let letters: String
    public let soundsLike: String
    public let example: String       // pinyin
    public let exampleHanzi: String
    public let exampleEnglish: String

    public init(letters: String, soundsLike: String, example: String, exampleHanzi: String, exampleEnglish: String) {
        self.letters = letters; self.soundsLike = soundsLike; self.example = example
        self.exampleHanzi = exampleHanzi; self.exampleEnglish = exampleEnglish
    }
}

public enum PinyinPrimer {
    /// The one-screen idea: every syllable = start sound + end sound + tone.
    public static let anatomy = (initial: "h", final: "ao", tone: Tone.third, syllable: "hǎo", hanzi: "好", english: "good")

    public static let intro = "Pinyin spells Chinese sounds with the Latin alphabet. Every syllable has a start, an end and a tone. Change the tone and you change the word."

    /// Letters that do not sound like English.
    public static let trickySounds: [PrimerSound] = [
        PrimerSound(letters: "x", soundsLike: "a soft \"sh\", smiling", example: "xiè xie", exampleHanzi: "谢谢", exampleEnglish: "thank you"),
        PrimerSound(letters: "q", soundsLike: "\"ch\" as in cheese", example: "qī", exampleHanzi: "七", exampleEnglish: "seven"),
        PrimerSound(letters: "zh", soundsLike: "\"j\" as in jar", example: "zhōng", exampleHanzi: "中", exampleEnglish: "middle"),
        PrimerSound(letters: "c", soundsLike: "\"ts\" as in cats", example: "cài", exampleHanzi: "菜", exampleEnglish: "dish"),
        PrimerSound(letters: "z", soundsLike: "\"ds\" as in kids", example: "zài jiàn", exampleHanzi: "再见", exampleEnglish: "goodbye"),
        PrimerSound(letters: "ü", soundsLike: "say \"ee\" with rounded lips", example: "lǜ", exampleHanzi: "绿", exampleEnglish: "green"),
    ]
}
