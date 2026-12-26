import Foundation

/// Everything the incentives system remembers. Codable; saved as one JSON file.
public struct IncentivesState: Codable, Equatable, Sendable {
    public var schemaVersion = 1
    public var totalXP = 0
    public var dailyGoalXP = IncentivesConfig.standard.defaultGoalXP
    /// Keyed by `Day.description` ("2026-12-20").
    public var days: [String: DayRecord] = [:]
    public var streak = StreakState()
    /// Achievement id → unlock date.
    public var unlocked: [String: Date] = [:]
    public var stats = LifetimeStats()
    public var deck = DeckSnapshot()
    public var reminder = ReminderSettings()

    public init() {}

    public func record(for day: Day) -> DayRecord { days[day.description] ?? DayRecord() }
}

public struct DayRecord: Codable, Equatable, Sendable {
    public var xp = 0
    public var reviews = 0
    public var againCount = 0
    public var wordsAdded = 0
    public var clipsFinished = 0
    public var watchSecondsByClip: [String: Double] = [:]
    public var watchXPByClip: [String: Int] = [:]
    public var goalMet = false
    /// A streak freeze covered this day.
    public var frozen = false
    public var perfectCounted = false
    public var earlyBird = false
    public var nightOwl = false

    public init() {}
    public var watchSeconds: Double { watchSecondsByClip.values.reduce(0, +) }
}

public struct StreakState: Codable, Equatable, Sendable {
    public var current = 0
    public var longest = 0
    /// Last day that reached `streakMinXP`.
    public var lastActiveDay: Day?
    public var freezes = 0
    public var freezesUsedTotal = 0
    public init() {}
}

public struct LifetimeStats: Codable, Equatable, Sendable {
    public var wordsAdded = 0
    public var reviews = 0
    public var finishedClipIDs: Set<String> = []
    public var watchSeconds = 0.0
    public var goalDaysMet = 0
    public var perfectDays = 0
    public var earlyBirdDays = 0
    public var nightOwlDays = 0
    public init() {}
}

public struct DeckSnapshot: Codable, Equatable, Sendable {
    public var totalCards = 0
    public var wordsKnown = 0
    /// Index 0 = HSK 1.
    public var hskKnown = [0, 0, 0, 0, 0, 0]
    public var hskLearning = [0, 0, 0, 0, 0, 0]
    public var highestMilestoneRewarded = 0
    public var hskLevelsRewarded: Set<Int> = []
    public init() {}
}

public struct ReminderSettings: Codable, Equatable, Sendable {
    public var enabled = false
    public var hour = 19
    public var minute = 0
    /// Also nudge at 21:30 if the streak is at risk.
    public var streakSaver = true
    public init() {}
}


// MARK: - Tolerant decoding
// Older or partially written files must never fail to load (a failure used to wipe progress).

extension KeyedDecodingContainer {
    fileprivate func value<T: Decodable>(_ key: Key, _ fallback: T) -> T {
        (try? decodeIfPresent(T.self, forKey: key)) ?? fallback
    }
}

extension IncentivesState {
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        schemaVersion = c.value(.schemaVersion, schemaVersion)
        totalXP = c.value(.totalXP, totalXP)
        dailyGoalXP = max(1, c.value(.dailyGoalXP, dailyGoalXP))
        days = c.value(.days, days)
        streak = c.value(.streak, streak)
        unlocked = c.value(.unlocked, unlocked)
        stats = c.value(.stats, stats)
        deck = c.value(.deck, deck)
        reminder = c.value(.reminder, reminder)
    }
}

extension DayRecord {
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        xp = c.value(.xp, xp); reviews = c.value(.reviews, reviews); againCount = c.value(.againCount, againCount)
        wordsAdded = c.value(.wordsAdded, wordsAdded); clipsFinished = c.value(.clipsFinished, clipsFinished)
        watchSecondsByClip = c.value(.watchSecondsByClip, watchSecondsByClip)
        watchXPByClip = c.value(.watchXPByClip, watchXPByClip)
        goalMet = c.value(.goalMet, goalMet); frozen = c.value(.frozen, frozen)
        perfectCounted = c.value(.perfectCounted, perfectCounted)
        earlyBird = c.value(.earlyBird, earlyBird); nightOwl = c.value(.nightOwl, nightOwl)
    }
}

extension StreakState {
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        current = c.value(.current, current); longest = c.value(.longest, longest)
        lastActiveDay = (try? c.decodeIfPresent(Day.self, forKey: .lastActiveDay)) ?? nil
        freezes = c.value(.freezes, freezes); freezesUsedTotal = c.value(.freezesUsedTotal, freezesUsedTotal)
    }
}

extension LifetimeStats {
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        wordsAdded = c.value(.wordsAdded, wordsAdded); reviews = c.value(.reviews, reviews)
        finishedClipIDs = c.value(.finishedClipIDs, finishedClipIDs)
        watchSeconds = c.value(.watchSeconds, watchSeconds); goalDaysMet = c.value(.goalDaysMet, goalDaysMet)
        perfectDays = c.value(.perfectDays, perfectDays); earlyBirdDays = c.value(.earlyBirdDays, earlyBirdDays)
        nightOwlDays = c.value(.nightOwlDays, nightOwlDays)
    }
}

extension DeckSnapshot {
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        totalCards = c.value(.totalCards, totalCards); wordsKnown = c.value(.wordsKnown, wordsKnown)
        hskKnown = c.value(.hskKnown, hskKnown); hskLearning = c.value(.hskLearning, hskLearning)
        highestMilestoneRewarded = c.value(.highestMilestoneRewarded, highestMilestoneRewarded)
        hskLevelsRewarded = c.value(.hskLevelsRewarded, hskLevelsRewarded)
    }
}

extension ReminderSettings {
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        enabled = c.value(.enabled, enabled); hour = c.value(.hour, hour)
        minute = c.value(.minute, minute); streakSaver = c.value(.streakSaver, streakSaver)
    }
}
