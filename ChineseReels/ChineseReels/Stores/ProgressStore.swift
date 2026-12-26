import Foundation
import Observation

enum XPEvent {
    case wordAdded, wordLookedUp, cardReviewed(Rating), clipWatched(String)
}

struct Achievement: Identifiable, Hashable {
    let id: String
    let title: String
    let detail: String
    let symbol: String
}

/// LEGACY. IncentivesStore (Packages/Incentives) is the single progress system the user sees.
/// This type is kept only because several views still report events to it; its toasts,
/// tab and achievements are no longer shown.
@Observable @MainActor
final class ProgressStore {
    private struct State: Codable {
        var xp = 0
        var xpByDay: [String: Int] = [:]
        var clipsWatched: Set<String> = []
        var unlocked: Set<String> = []
        var longestStreak = 0
        var dailyGoalXP = 50
    }

    var xp: Int = 0 { didSet { save() } }
    var xpByDay: [String: Int] = [:] { didSet { save() } }
    var clipsWatched: Set<String> = [] { didSet { save() } }
    var unlocked: Set<String> = [] { didSet { save() } }
    var longestStreak: Int = 0 { didSet { save() } }
    var dailyGoalXP: Int = 50 {
        didSet {
            save()
            if !loading, oldValue != dailyGoalXP { onGoalChange?(dailyGoalXP) }
        }
    }
    /// Legacy shim: the app wires this to IncentivesStore.setDailyGoal so onboarding stays in sync.
    @ObservationIgnored var onGoalChange: ((Int) -> Void)?
    var recentlyUnlocked: Achievement?

    @ObservationIgnored private var loading = false

    static let allAchievements: [Achievement] = [
        Achievement(id: "first_word", title: "First Word", detail: "Add your first flashcard", symbol: "sparkles"),
        Achievement(id: "cards_10", title: "Collector", detail: "Have 10 flashcards", symbol: "rectangle.stack"),
        Achievement(id: "cards_50", title: "Hoarder", detail: "Have 50 flashcards", symbol: "rectangle.stack.fill"),
        Achievement(id: "cards_100", title: "Lexicon", detail: "Have 100 flashcards", symbol: "books.vertical.fill"),
        Achievement(id: "known_10", title: "It's Sticking", detail: "Know 10 words", symbol: "brain"),
        Achievement(id: "known_50", title: "Fluent-ish", detail: "Know 50 words", symbol: "brain.head.profile"),
        Achievement(id: "streak_3", title: "Warming Up", detail: "3-day streak", symbol: "flame"),
        Achievement(id: "streak_7", title: "On Fire", detail: "7-day streak", symbol: "flame.fill"),
        Achievement(id: "streak_30", title: "Unstoppable", detail: "30-day streak", symbol: "bolt.fill"),
        Achievement(id: "clips_5", title: "Binge Learner", detail: "Watch 5 reels", symbol: "play.rectangle"),
        Achievement(id: "clips_25", title: "Couch Scholar", detail: "Watch 25 reels", symbol: "play.rectangle.fill"),
        Achievement(id: "daily_goal", title: "Goal Getter", detail: "Hit your daily XP goal", symbol: "target"),
    ]

    init() {
        loading = true
        if let s = Persistence.load(State.self, from: "progress.json") {
            xp = s.xp; xpByDay = s.xpByDay; clipsWatched = s.clipsWatched
            unlocked = s.unlocked; longestStreak = s.longestStreak; dailyGoalXP = s.dailyGoalXP
        }
        loading = false
    }

    // MARK: Derived

    static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func key(for date: Date) -> String { dayFormatter.string(from: date) }

    var todayXP: Int { xpByDay[Self.key(for: .now)] ?? 0 }

    /// Level n needs 100*n XP to pass. Level starts at 1.
    private var levelInfo: (level: Int, into: Int, next: Int) {
        var remaining = xp
        var level = 1
        while remaining >= 100 * level {
            remaining -= 100 * level
            level += 1
        }
        return (level, remaining, 100 * level)
    }
    var level: Int { levelInfo.level }
    var xpIntoLevel: Int { levelInfo.into }
    var xpForNextLevel: Int { levelInfo.next }

    /// Consecutive active days ending today (or yesterday, if today not active yet).
    var currentStreak: Int {
        let cal = Calendar.current
        var day = cal.startOfDay(for: .now)
        if (xpByDay[Self.key(for: day)] ?? 0) == 0 {
            day = cal.date(byAdding: .day, value: -1, to: day)!
        }
        var count = 0
        while (xpByDay[Self.key(for: day)] ?? 0) > 0 {
            count += 1
            day = cal.date(byAdding: .day, value: -1, to: day)!
        }
        return count
    }

    var dailyGoalProgress: Double {
        guard dailyGoalXP > 0 else { return 1 }
        return min(1, Double(todayXP) / Double(dailyGoalXP))
    }

    // MARK: Actions

    func award(_ event: XPEvent) {
        let amount: Int
        switch event {
        case .wordAdded: amount = 5
        case .wordLookedUp: amount = 1
        case .cardReviewed(let r):
            switch r {
            case .again: amount = 1
            case .hard: amount = 2
            case .good, .easy: amount = 3
            }
        case .clipWatched(let id):
            guard !clipsWatched.contains(id) else { return }
            clipsWatched.insert(id)
            amount = 10
        }
        let key = Self.key(for: .now)
        xpByDay[key, default: 0] += amount
        xp += amount
        longestStreak = max(longestStreak, currentStreak)
        checkActivityAchievements()
    }

    func checkAchievements(deck: DeckStore) {
        let total = deck.cards.count
        let known = deck.knownCount
        if total >= 1 { unlock("first_word") }
        if total >= 10 { unlock("cards_10") }
        if total >= 50 { unlock("cards_50") }
        if total >= 100 { unlock("cards_100") }
        if known >= 10 { unlock("known_10") }
        if known >= 50 { unlock("known_50") }
        checkActivityAchievements()
    }

    private func checkActivityAchievements() {
        let s = currentStreak
        if s >= 3 { unlock("streak_3") }
        if s >= 7 { unlock("streak_7") }
        if s >= 30 { unlock("streak_30") }
        if clipsWatched.count >= 5 { unlock("clips_5") }
        if clipsWatched.count >= 25 { unlock("clips_25") }
        if todayXP >= dailyGoalXP { unlock("daily_goal") }
    }

    private func unlock(_ id: String) {
        guard !unlocked.contains(id),
              let a = Self.allAchievements.first(where: { $0.id == id }) else { return }
        unlocked.insert(id)
        recentlyUnlocked = a
    }

    func reset() {
        loading = true
        xp = 0; xpByDay = [:]; clipsWatched = []; unlocked = []; longestStreak = 0
        loading = false
        save()
    }

    private func save() {
        guard !loading else { return }
        Persistence.save(State(xp: xp, xpByDay: xpByDay, clipsWatched: clipsWatched,
                               unlocked: unlocked, longestStreak: longestStreak,
                               dailyGoalXP: dailyGoalXP), to: "progress.json")
    }
}
