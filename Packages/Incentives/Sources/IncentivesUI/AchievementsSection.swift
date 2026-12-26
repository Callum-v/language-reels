import SwiftUI
import IncentivesCore

/// Badge grid grouped by category. Locked badges are grey with a progress ring.
public struct AchievementsSection: View {
    @Environment(IncentivesStore.self) private var store
    @State private var selected: AchievementProgress?
    public init() {}

    private let columns = [GridItem(.adaptive(minimum: 76), spacing: 12)]

    public var body: some View {
        let all = store.engine.achievementProgress
        let unlocked = all.filter(\.isUnlocked).count
        IncentiveCard(title: "Achievements", symbol: "trophy.fill", tint: .yellow) {
            Text("\(unlocked) of \(all.count) unlocked").font(.subheadline).foregroundStyle(.secondary)
            ForEach(AchievementCategory.allCases, id: \.self) { category in
                let items = all.filter { $0.achievement.category == category }
                if !items.isEmpty {
                    Text(category.rawValue).font(.caption.bold()).foregroundStyle(.secondary).padding(.top, 4)
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(items) { item in
                            Button { selected = item } label: { AchievementBadge(progress: item) }
                                .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .sheet(item: $selected) { item in
            AchievementDetail(progress: item).presentationDetents([.height(320)])
        }
    }
}

struct AchievementBadge: View {
    let progress: AchievementProgress

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(progress.isUnlocked ? AnyShapeStyle(Color.yellow.gradient) : AnyShapeStyle(Color.gray.opacity(0.15)))
                if !progress.isUnlocked {
                    Circle()
                        .trim(from: 0, to: progress.fraction)
                        .stroke(Color.yellow, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                Image(systemName: progress.achievement.symbol)
                    .font(.title2)
                    .foregroundStyle(progress.isUnlocked ? Color.white : Color.gray)
            }
            .frame(width: 56, height: 56)
            Text(progress.achievement.title)
                .font(.caption2)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .foregroundStyle(progress.isUnlocked ? Color.primary : Color.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityValue(progress.isUnlocked ? "Unlocked" : "Locked, \(Int(progress.fraction * 100)) percent")
    }
}

struct AchievementDetail: View {
    let progress: AchievementProgress

    var body: some View {
        VStack(spacing: 14) {
            AchievementBadge(progress: progress).scaleEffect(1.4).frame(height: 110)
            Text(progress.achievement.detail).font(.body).multilineTextAlignment(.center)
            if let date = progress.unlockedAt {
                Text("Unlocked \(date.formatted(date: .abbreviated, time: .omitted))")
                    .font(.subheadline).foregroundStyle(.secondary)
            } else {
                Text("\(min(progress.current, progress.achievement.target)) / \(progress.achievement.target)")
                    .font(.headline.monospacedDigit())
                ProgressBar(fraction: progress.fraction, tint: .yellow).frame(maxWidth: 220)
            }
        }
        .padding(24)
    }
}

#Preview {
    AchievementsSection().environment(IncentivesStore.preview()).padding()
}
