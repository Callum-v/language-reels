import SwiftUI
import IncentivesCore

public extension Reward {
    var title: String {
        switch self {
        case let .xp(n, _): return "+\(n) XP"
        case .dailyGoalMet: return "Daily goal complete!"
        case let .streakExtended(days): return "\(days)-day streak!"
        case let .streakFreezeUsed(days): return days == 1 ? "Streak freeze used" : "\(days) streak freezes used"
        case .streakFreezeEarned: return "Streak freeze earned"
        case let .streakLost(previous): return "Your \(previous)-day streak ended"
        case let .levelUp(level, _): return "Level \(level)!"
        case let .achievement(a): return a.title
        case let .wordsKnownMilestone(m): return "\(m.words) words known!"
        case let .hskLevelComplete(level): return "HSK \(level) complete!"
        }
    }

    var subtitle: String {
        switch self {
        case let .xp(_, reason): return reason
        case let .dailyGoalMet(goal): return "You earned \(goal) XP today. 太棒了 (tài bàng le)!"
        case .streakExtended: return "Come back tomorrow to keep it going."
        case .streakFreezeUsed: return "Your streak is safe. Practise today to keep it."
        case let .streakFreezeEarned(total): return "You now have \(total). It saves your streak on a missed day."
        case .streakLost: return "Every streak starts at one. 加油 (jiāyóu)!"
        case let .levelUp(level, title):
            let t = Levels.title(for: level)
            return "\(t.hanzi) (\(t.pinyin)) · \(title)"
        case let .achievement(a): return a.detail
        case let .wordsKnownMilestone(m): return m.meaning
        case let .hskLevelComplete(level): return "You know every HSK \(level) word."
        }
    }

    var symbol: String {
        switch self {
        case .xp: return "star.fill"
        case .dailyGoalMet: return "target"
        case .streakExtended: return "flame.fill"
        case .streakFreezeUsed, .streakFreezeEarned: return "snowflake"
        case .streakLost: return "flame"
        case .levelUp: return "arrow.up.circle.fill"
        case let .achievement(a): return a.symbol
        case .wordsKnownMilestone: return "brain.head.profile"
        case let .hskLevelComplete(level): return "\(level).circle.fill"
        }
    }

    var tint: Color {
        switch self {
        case .xp, .levelUp: return .purple
        case .dailyGoalMet: return .teal
        case .streakExtended, .streakLost: return .orange
        case .streakFreezeUsed, .streakFreezeEarned: return .cyan
        case .achievement: return .yellow
        case .wordsKnownMilestone: return .pink
        case .hskLevelComplete: return .red
        }
    }
}
