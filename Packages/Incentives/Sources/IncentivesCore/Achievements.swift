import Foundation

/// What an achievement measures. The engine reads the current value from state.
public enum AchievementMetric: Hashable, Sendable {
    case wordsAdded
    case wordsKnown
    case longestStreak
    case totalReviews
    case clipsFinished
    case goalDaysMet
    case freezesUsed
    case perfectDays
    case earlyBirdDays
    case nightOwlDays
    case level
    case hskKnown(level: Int)
}

public enum AchievementCategory: String, CaseIterable, Sendable {
    case words = "Words"
    case streaks = "Streaks"
    case practice = "Practice"
    case hsk = "HSK"
    case fun = "Just for fun"
}

public struct Achievement: Identifiable, Hashable, Sendable {
    public var id: String
    public var title: String
    public var detail: String
    /// SF Symbol name.
    public var symbol: String
    public var category: AchievementCategory
    public var metric: AchievementMetric
    public var target: Int
}

public struct AchievementProgress: Identifiable, Equatable, Sendable {
    public var achievement: Achievement
    public var current: Int
    public var unlockedAt: Date?
    public var id: String { achievement.id }
    public var isUnlocked: Bool { unlockedAt != nil }
    public var fraction: Double { min(1, Double(current) / Double(max(1, achievement.target))) }
}

public enum AchievementCatalog {
    public static let all: [Achievement] = {
        var a: [Achievement] = []
        func add(_ id: String, _ title: String, _ detail: String, _ symbol: String,
                 _ cat: AchievementCategory, _ metric: AchievementMetric, _ target: Int) {
            a.append(Achievement(id: id, title: title, detail: detail, symbol: symbol,
                                 category: cat, metric: metric, target: target))
        }
        // Words collected from reels
        add("added_1", "First catch", "Add your first word from a reel.", "hand.tap.fill", .words, .wordsAdded, 1)
        add("added_25", "Word collector", "Add 25 words to your deck.", "tray.full.fill", .words, .wordsAdded, 25)
        add("added_100", "Word hoarder", "Add 100 words to your deck.", "archivebox.fill", .words, .wordsAdded, 100)
        add("added_500", "Walking dictionary", "Add 500 words to your deck.", "books.vertical.fill", .words, .wordsAdded, 500)
        // Words known (mature cards)
        add("known_1", "It stuck!", "Know your first word (21+ day memory).", "brain.head.profile", .words, .wordsKnown, 1)
        add("known_10", "Ten down", "Know 10 words.", "10.circle.fill", .words, .wordsKnown, 10)
        add("known_50", "Half a hundred", "Know 50 words.", "50.circle.fill", .words, .wordsKnown, 50)
        add("known_100", "Centurion", "Know 100 words.", "star.circle.fill", .words, .wordsKnown, 100)
        add("known_300", "Conversationalist", "Know 300 words.", "bubble.left.and.bubble.right.fill", .words, .wordsKnown, 300)
        add("known_1000", "一千 (yì qiān)", "Know 1,000 words.", "crown.fill", .words, .wordsKnown, 1000)
        // Streaks
        add("streak_3", "Warming up", "Reach a 3-day streak.", "flame", .streaks, .longestStreak, 3)
        add("streak_7", "One week", "Reach a 7-day streak.", "flame.fill", .streaks, .longestStreak, 7)
        add("streak_30", "One month", "Reach a 30-day streak.", "flame.circle.fill", .streaks, .longestStreak, 30)
        add("streak_100", "Unstoppable", "Reach a 100-day streak.", "bolt.fill", .streaks, .longestStreak, 100)
        add("streak_365", "一年 (yì nián)", "Reach a 365-day streak.", "trophy.fill", .streaks, .longestStreak, 365)
        add("freeze_1", "Saved by the ice", "Have a streak freeze save your streak.", "snowflake", .streaks, .freezesUsed, 1)
        // Practice
        add("goal_1", "Goal getter", "Hit your daily goal.", "target", .practice, .goalDaysMet, 1)
        add("goal_30", "Habit formed", "Hit your daily goal on 30 days.", "calendar.badge.checkmark", .practice, .goalDaysMet, 30)
        add("reviews_100", "Card shark", "Do 100 flashcard reviews.", "rectangle.stack.fill", .practice, .totalReviews, 100)
        add("reviews_1000", "Review machine", "Do 1,000 flashcard reviews.", "rectangle.stack.badge.plus", .practice, .totalReviews, 1000)
        add("clips_1", "First reel", "Watch a reel to the end.", "play.circle.fill", .practice, .clipsFinished, 1)
        add("clips_10", "Binge learner", "Finish 10 different reels.", "play.rectangle.on.rectangle.fill", .practice, .clipsFinished, 10)
        add("clips_50", "Seen them all", "Finish 50 different reels.", "film.stack.fill", .practice, .clipsFinished, 50)
        add("level_5", "学生 Student", "Reach level 5.", "graduationcap.fill", .practice, .level, 5)
        add("level_10", "Double digits", "Reach level 10.", "medal.fill", .practice, .level, 10)
        // HSK
        add("hsk1_half", "HSK 1 halfway", "Know half of the HSK 1 words.", "1.circle", .hsk, .hskKnown(level: 1), HSK.wordsPerLevel[0] / 2)
        for lvl in HSK.levels {
            add("hsk\(lvl)_done", "HSK \(lvl) complete", "Know every HSK \(lvl) word.", "\(lvl).circle.fill",
                .hsk, .hskKnown(level: lvl), HSK.wordsPerLevel[lvl - 1])
        }
        // Fun
        add("perfect_day", "Flawless", "Do 20+ reviews in a day without pressing Again.", "sparkles", .fun, .perfectDays, 1)
        add("early_bird", "Early bird", "Review before 7 am.", "sunrise.fill", .fun, .earlyBirdDays, 1)
        add("night_owl", "Night owl", "Review after 11 pm.", "moon.stars.fill", .fun, .nightOwlDays, 1)
        return a
    }()

    public static func achievement(id: String) -> Achievement? { all.first { $0.id == id } }
}
