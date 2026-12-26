import Foundation

/// Things the app reports. Each one may earn XP and unlock rewards.
public enum IncentiveEvent: Equatable, Sendable {
    /// The user tapped a word in a reel and added it to the flashcard bank.
    case wordAdded(hanzi: String)
    /// One flashcard review. `rating` is 1 Again, 2 Hard, 3 Good, 4 Easy. `wasNew` = first ever review.
    case cardReviewed(hanzi: String, rating: Int, wasNew: Bool)
    /// Watch time on a clip since the last report (send in chunks, e.g. when the reel scrolls away).
    case clipWatched(clipID: String, seconds: Double)
    /// The user watched a clip to the end.
    case clipFinished(clipID: String)
}

/// The deck, as the incentives engine needs to see it. Send the whole deck via `syncDeck`.
public struct DeckWordSummary: Hashable, Codable, Sendable {
    public var hanzi: String
    /// HSK level 1-6 if known (from the manifest word or the dictionary).
    public var hsk: Int?
    /// Card.isMature: in review with stability >= 21 days. This is what "known" means.
    public var isMature: Bool

    public init(hanzi: String, hsk: Int? = nil, isMature: Bool) {
        self.hanzi = hanzi; self.hsk = hsk; self.isMature = isMature
    }
}

/// Something worth showing the user right away (toast, confetti, haptic).
public enum Reward: Equatable, Sendable {
    case xp(Int, reason: String)
    case dailyGoalMet(goalXP: Int)
    case streakExtended(days: Int)
    case streakFreezeUsed(daysSaved: Int)
    case streakFreezeEarned(total: Int)
    case streakLost(previous: Int)
    case levelUp(level: Int, title: String)
    case achievement(Achievement)
    case wordsKnownMilestone(Milestone)
    case hskLevelComplete(level: Int)

    /// Big moments deserve a full celebration; XP ticks only get a small toast.
    public var isMajor: Bool {
        switch self {
        case .xp, .streakExtended: return false
        default: return true
        }
    }
}
