import Foundation

/// All tunable numbers in one place.
public struct IncentivesConfig: Sendable {
    // XP
    public var xpWordAdded = 5
    /// XP per rating: Again, Hard, Good, Easy. Again still pays: showing up matters.
    public var xpReview = [2, 4, 5, 5]
    public var xpNewCardBonus = 3
    /// Watch XP: 1 XP per this many seconds, capped per clip per day.
    public var secondsPerWatchXP = 10.0
    public var maxWatchXPPerClipPerDay = 10
    public var xpClipFinishedFirstTime = 10
    public var xpClipFinishedRewatch = 3
    public var xpDailyGoalBonus = 10

    // Streaks
    /// XP needed on a day for it to count toward the streak. Low on purpose: one clip or a few reviews.
    public var streakMinXP = 10
    /// A freeze is earned every this many streak days.
    public var freezeEveryDays = 7
    public var maxFreezes = 2

    // Daily goal choices (XP), shown in the goal picker.
    public var goalOptions: [DailyGoal] = [
        DailyGoal(xp: 20, name: "Casual"),
        DailyGoal(xp: 50, name: "Regular"),
        DailyGoal(xp: 100, name: "Serious"),
        DailyGoal(xp: 150, name: "Intense"),
    ]
    public var defaultGoalXP = 50

    public init() {}
    public static let standard = IncentivesConfig()
}

public struct DailyGoal: Hashable, Sendable, Identifiable {
    public var xp: Int
    public var name: String
    public var id: Int { xp }
    public init(xp: Int, name: String) { self.xp = xp; self.name = name }
}
