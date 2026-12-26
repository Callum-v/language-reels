import Foundation

/// Pure, deterministic rules. Give it events and a clock; it updates `state` and returns rewards.
/// No I/O, no UI: the SwiftUI store in IncentivesUI wraps this and saves `state`.
public struct IncentivesEngine: Sendable {
    public var state: IncentivesState
    public var config: IncentivesConfig
    public var calendar: Calendar

    public init(state: IncentivesState = IncentivesState(),
                config: IncentivesConfig = .standard,
                calendar: Calendar = .current) {
        self.state = state
        self.config = config
        self.calendar = calendar
    }

    // MARK: - Inputs

    /// Call on launch and when the app comes to the foreground: spends freezes or ends the streak
    /// for days that were missed. Safe to call any number of times.
    @discardableResult
    public mutating func reconcile(now: Date = .now) -> [Reward] {
        let today = Day(now, calendar: calendar)
        guard state.streak.current > 0, let last = state.streak.lastActiveDay else { return [] }
        let gap = last.days(to: today, calendar: calendar)
        guard gap > 1 else { return [] }
        let missed = gap - 1
        if missed <= state.streak.freezes {
            state.streak.freezes -= missed
            state.streak.freezesUsedTotal += missed
            for i in 1...missed {
                let d = last.adding(days: i, calendar: calendar)
                var r = state.record(for: d)
                r.frozen = true
                state.days[d.description] = r
            }
            state.streak.lastActiveDay = today.adding(days: -1, calendar: calendar)
            return [.streakFreezeUsed(daysSaved: missed)] + checkAchievements(now: now)
        } else {
            let previous = state.streak.current
            state.streak.current = 0
            return [.streakLost(previous: previous)]
        }
    }

    @discardableResult
    public mutating func record(_ event: IncentiveEvent, now: Date = .now) -> [Reward] {
        var rewards = reconcile(now: now)
        let today = Day(now, calendar: calendar)
        var day = state.record(for: today)
        var xp = 0
        var reason = ""

        switch event {
        case .wordAdded:
            state.stats.wordsAdded += 1
            day.wordsAdded += 1
            xp = config.xpWordAdded
            reason = "Word added"

        case let .cardReviewed(_, rating, wasNew):
            let r = min(max(rating, 1), 4)
            state.stats.reviews += 1
            day.reviews += 1
            if r == 1 { day.againCount += 1 }
            xp = config.xpReview[r - 1] + (wasNew ? config.xpNewCardBonus : 0)
            reason = wasNew ? "New card" : "Review"
            if !day.perfectCounted && day.reviews >= 20 && day.againCount == 0 {
                day.perfectCounted = true
                state.stats.perfectDays += 1
            }
            let hour = calendar.component(.hour, from: now)
            if hour < 7 && !day.earlyBird { day.earlyBird = true; state.stats.earlyBirdDays += 1 }
            if hour >= 23 && !day.nightOwl { day.nightOwl = true; state.stats.nightOwlDays += 1 }

        case let .clipWatched(clipID, seconds):
            guard seconds > 0 else { break }
            state.stats.watchSeconds += seconds
            let total = day.watchSecondsByClip[clipID, default: 0] + seconds
            day.watchSecondsByClip[clipID] = total
            let earnedSoFar = day.watchXPByClip[clipID, default: 0]
            let perXP = max(config.secondsPerWatchXP, 0.1)
            let rawXP = total / perXP
            let allowed = min(config.maxWatchXPPerClipPerDay, rawXP.isFinite ? Int(min(rawXP, 1_000_000)) : 0)
            xp = max(0, allowed - earnedSoFar)
            day.watchXPByClip[clipID] = earnedSoFar + xp
            reason = "Watching"

        case let .clipFinished(clipID):
            day.clipsFinished += 1
            let first = state.stats.finishedClipIDs.insert(clipID).inserted
            xp = first ? config.xpClipFinishedFirstTime : config.xpClipFinishedRewatch
            reason = first ? "New reel finished" : "Reel rewatched"
        }

        state.days[today.description] = day
        if xp > 0 { rewards += award(xp, reason: reason, on: today) }
        rewards += checkAchievements(now: now)
        return rewards
    }

    /// Send the whole deck after it changes (word added, review done, app launch).
    @discardableResult
    public mutating func syncDeck(_ words: [DeckWordSummary], now: Date = .now) -> [Reward] {
        var snap = state.deck
        var known = [0, 0, 0, 0, 0, 0]
        var learning = [0, 0, 0, 0, 0, 0]
        var seen = Set<String>()
        var knownCount = 0
        for w in words where seen.insert(w.hanzi).inserted {
            if w.isMature { knownCount += 1 }
            guard let h = w.hsk, HSK.levels.contains(h) else { continue }
            if w.isMature { known[h - 1] += 1 } else { learning[h - 1] += 1 }
        }
        snap.totalCards = seen.count
        snap.wordsKnown = knownCount
        snap.hskKnown = known
        snap.hskLearning = learning

        var rewards: [Reward] = []
        if let m = Milestones.reached(knownCount), m.words > snap.highestMilestoneRewarded {
            snap.highestMilestoneRewarded = m.words
            rewards.append(.wordsKnownMilestone(m))
        }
        for lvl in HSK.levels where known[lvl - 1] >= HSK.wordsPerLevel[lvl - 1] {
            if snap.hskLevelsRewarded.insert(lvl).inserted { rewards.append(.hskLevelComplete(level: lvl)) }
        }
        state.deck = snap
        rewards += checkAchievements(now: now)
        return rewards
    }

    @discardableResult
    public mutating func setDailyGoal(xp: Int, now: Date = .now) -> [Reward] {
        state.dailyGoalXP = max(1, xp)
        // Lowering the goal below today's XP counts as meeting it, without the bonus.
        let today = Day(now, calendar: calendar)
        var day = state.record(for: today)
        if !day.goalMet && day.xp >= state.dailyGoalXP {
            day.goalMet = true
            state.stats.goalDaysMet += 1
            state.days[today.description] = day
        }
        return checkAchievements(now: now)
    }

    // MARK: - Read-only views of state

    public func today(now: Date = .now) -> DayRecord { state.record(for: Day(now, calendar: calendar)) }

    public func isStreakActiveToday(now: Date = .now) -> Bool {
        state.streak.lastActiveDay == Day(now, calendar: calendar)
    }

    /// The streak is alive but today doesn't count yet.
    public func isStreakAtRisk(now: Date = .now) -> Bool {
        state.streak.current > 0 && !isStreakActiveToday(now: now)
    }

    public func xpNeededForStreakToday(now: Date = .now) -> Int {
        isStreakActiveToday(now: now) ? 0 : max(0, config.streakMinXP - today(now: now).xp)
    }

    public var level: LevelInfo { Levels.info(forXP: state.totalXP) }

    public func goalFraction(now: Date = .now) -> Double {
        min(1, Double(today(now: now).xp) / Double(max(1, state.dailyGoalXP)))
    }

    /// Oldest first, ending today.
    public func recentDays(_ count: Int = 7, now: Date = .now) -> [(day: Day, record: DayRecord)] {
        let today = Day(now, calendar: calendar)
        return (0..<count).reversed().map { offset in
            let d = today.adding(days: -offset, calendar: calendar)
            return (d, state.record(for: d))
        }
    }

    public var hskProgress: [HSKLevelProgress] {
        HSK.levels.map { lvl in
            HSKLevelProgress(level: lvl, known: state.deck.hskKnown[lvl - 1],
                             learning: state.deck.hskLearning[lvl - 1], total: HSK.wordsPerLevel[lvl - 1])
        }
    }

    public var estimatedHSKLevel: Int { HSK.estimatedLevel(hskProgress) }

    public var nextMilestone: Milestone? { Milestones.next(after: state.deck.wordsKnown) }

    public var achievementProgress: [AchievementProgress] {
        AchievementCatalog.all.map {
            AchievementProgress(achievement: $0, current: value(of: $0.metric), unlockedAt: state.unlocked[$0.id])
        }
    }

    public func value(of metric: AchievementMetric) -> Int {
        switch metric {
        case .wordsAdded: return state.stats.wordsAdded
        case .wordsKnown: return state.deck.wordsKnown
        case .longestStreak: return state.streak.longest
        case .totalReviews: return state.stats.reviews
        case .clipsFinished: return state.stats.finishedClipIDs.count
        case .goalDaysMet: return state.stats.goalDaysMet
        case .freezesUsed: return state.streak.freezesUsedTotal
        case .perfectDays: return state.stats.perfectDays
        case .earlyBirdDays: return state.stats.earlyBirdDays
        case .nightOwlDays: return state.stats.nightOwlDays
        case .level: return level.level
        case let .hskKnown(lvl): return HSK.levels.contains(lvl) ? state.deck.hskKnown[lvl - 1] : 0
        }
    }

    // MARK: - Internals

    private mutating func award(_ amount: Int, reason: String, on today: Day) -> [Reward] {
        var rewards: [Reward] = [.xp(amount, reason: reason)]
        let levelBefore = level.level
        var day = state.record(for: today)
        state.totalXP += amount
        day.xp += amount

        if !day.goalMet && day.xp >= state.dailyGoalXP {
            day.goalMet = true
            state.stats.goalDaysMet += 1
            state.totalXP += config.xpDailyGoalBonus
            day.xp += config.xpDailyGoalBonus
            rewards.append(.dailyGoalMet(goalXP: state.dailyGoalXP))
        }
        state.days[today.description] = day

        if day.xp >= config.streakMinXP && state.streak.lastActiveDay != today {
            let yesterday = today.adding(days: -1, calendar: calendar)
            let continues = state.streak.current > 0 && state.streak.lastActiveDay == yesterday
            state.streak.current = continues ? state.streak.current + 1 : 1
            state.streak.lastActiveDay = today
            state.streak.longest = max(state.streak.longest, state.streak.current)
            rewards.append(.streakExtended(days: state.streak.current))
            if state.streak.current % config.freezeEveryDays == 0 && state.streak.freezes < config.maxFreezes {
                state.streak.freezes += 1
                rewards.append(.streakFreezeEarned(total: state.streak.freezes))
            }
        }

        let levelAfter = level.level
        if levelAfter > levelBefore {
            rewards.append(.levelUp(level: levelAfter, title: Levels.title(for: levelAfter).english))
        }
        return rewards
    }

    private mutating func checkAchievements(now: Date) -> [Reward] {
        var rewards: [Reward] = []
        for a in AchievementCatalog.all where state.unlocked[a.id] == nil {
            if value(of: a.metric) >= a.target {
                state.unlocked[a.id] = now
                rewards.append(.achievement(a))
            }
        }
        return rewards
    }
}
