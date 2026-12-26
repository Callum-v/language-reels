import Foundation

// MARK: - Levels

public struct LevelInfo: Equatable, Sendable {
    public var level: Int
    public var title: LevelTitle
    /// XP earned inside the current level, and XP the level spans.
    public var xpIntoLevel: Int
    public var xpForLevel: Int
    public var fraction: Double { xpForLevel == 0 ? 0 : Double(xpIntoLevel) / Double(xpForLevel) }
    public var xpToNext: Int { xpForLevel - xpIntoLevel }
}

public struct LevelTitle: Equatable, Sendable {
    public var hanzi: String
    public var pinyin: String
    public var english: String
}

public enum Levels {
    /// Total XP needed to reach `level`: 0, 50, 150, 300, 500, 750... (25·n·(n−1)).
    public static func xpToReach(_ level: Int) -> Int { 25 * level * (level - 1) }

    public static func level(forXP xp: Int) -> Int {
        var n = 1
        while xpToReach(n + 1) <= xp { n += 1 }
        return n
    }

    public static func info(forXP xp: Int) -> LevelInfo {
        let n = level(forXP: xp)
        let base = xpToReach(n)
        return LevelInfo(level: n, title: title(for: n), xpIntoLevel: xp - base, xpForLevel: xpToReach(n + 1) - base)
    }

    public static func title(for level: Int) -> LevelTitle {
        switch level {
        case ..<3:   return LevelTitle(hanzi: "新手", pinyin: "xīnshǒu", english: "Newcomer")
        case 3..<5:  return LevelTitle(hanzi: "入门", pinyin: "rùmén", english: "Getting started")
        case 5..<8:  return LevelTitle(hanzi: "学生", pinyin: "xuésheng", english: "Student")
        case 8..<12: return LevelTitle(hanzi: "进步", pinyin: "jìnbù", english: "Making progress")
        case 12..<17: return LevelTitle(hanzi: "熟练", pinyin: "shúliàn", english: "Skilled")
        case 17..<25: return LevelTitle(hanzi: "高手", pinyin: "gāoshǒu", english: "Expert")
        default:     return LevelTitle(hanzi: "大师", pinyin: "dàshī", english: "Master")
        }
    }
}

// MARK: - Words-known milestones

public struct Milestone: Equatable, Hashable, Sendable {
    public var words: Int
    /// What this many words roughly unlocks, to make the number feel real.
    public var meaning: String
}

public enum Milestones {
    public static let all: [Milestone] = [
        Milestone(words: 10, meaning: "Enough to greet someone and say thanks."),
        Milestone(words: 25, meaning: "You can order a drink and count to ten."),
        Milestone(words: 50, meaning: "Simple self-introductions are within reach."),
        Milestone(words: 100, meaning: "You'll recognise words in most beginner clips."),
        Milestone(words: 150, meaning: "That's the size of the whole HSK 1 list."),
        Milestone(words: 300, meaning: "HSK 2 territory: everyday small talk."),
        Milestone(words: 600, meaning: "HSK 3: you can get by on a trip to China."),
        Milestone(words: 1000, meaning: "Around 80% of words in everyday speech."),
        Milestone(words: 1200, meaning: "HSK 4: discuss a wide range of topics."),
        Milestone(words: 2500, meaning: "HSK 5: read newspapers and watch TV."),
        Milestone(words: 5000, meaning: "HSK 6: fluent in most situations."),
    ]

    public static func next(after known: Int) -> Milestone? { all.first { $0.words > known } }
    public static func reached(_ known: Int) -> Milestone? { all.last { $0.words <= known } }
}

// MARK: - HSK

public struct HSKLevelProgress: Equatable, Identifiable, Sendable {
    public var level: Int
    public var known: Int
    public var learning: Int
    public var total: Int
    public var id: Int { level }
    public var fraction: Double { total == 0 ? 0 : min(1, Double(known) / Double(total)) }
    public var isComplete: Bool { known >= total }
}

public enum HSK {
    /// New words introduced at each HSK 2.0 level (cumulative 150 / 300 / 600 / 1200 / 2500 / 5000).
    public static let wordsPerLevel = [150, 150, 300, 600, 1300, 2500]
    public static let levels = 1...6

    /// A level counts as "complete" for the estimate at 80% known.
    public static let estimateThreshold = 0.8

    /// Highest level whose words (and all levels below) are at least 80% known. 0 = not yet HSK 1.
    public static func estimatedLevel(_ progress: [HSKLevelProgress]) -> Int {
        var result = 0
        for p in progress.sorted(by: { $0.level < $1.level }) {
            guard p.fraction >= estimateThreshold else { break }
            result = p.level
        }
        return result
    }
}
