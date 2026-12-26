import SwiftUI
import IncentivesCore

/// Flame + streak count for a toolbar or header. Grey until today counts.
public struct StreakBadge: View {
    @Environment(IncentivesStore.self) private var store
    public init() {}

    public var body: some View {
        let active = store.engine.isStreakActiveToday(now: store.now)
        HStack(spacing: 3) {
            Image(systemName: "flame.fill")
            Text("\(store.state.streak.current)").monospacedDigit().fontWeight(.bold)
        }
        .font(.subheadline)
        .foregroundStyle(active ? Color.orange : Color.secondary)
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background((active ? Color.orange : Color.gray).opacity(0.15), in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(store.state.streak.current) day streak\(active ? "" : ", not done today")")
    }
}

#Preview {
    StreakBadge().environment(IncentivesStore.preview()).padding()
}
