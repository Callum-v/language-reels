import SwiftUI
import IncentivesCore

struct LevelCard: View {
    @Environment(IncentivesStore.self) private var store

    var body: some View {
        let info = store.engine.level
        IncentiveCard(title: "Level", symbol: "star.fill", tint: .purple) {
            HStack(alignment: .center, spacing: 16) {
                Text("\(info.level)")
                    .font(.system(size: 40, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: 70, height: 70)
                    .background(Color.purple.gradient, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(info.title.hanzi).font(.title2.bold())
                    Text(info.title.pinyin).font(.subheadline).foregroundStyle(.purple)
                    Text(info.title.english).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            ProgressBar(fraction: info.fraction, tint: .purple)
            HStack {
                Text("\(store.state.totalXP) XP total")
                Spacer()
                Text("\(info.xpToNext) XP to level \(info.level + 1)")
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }
}

#Preview {
    LevelCard().environment(IncentivesStore.preview()).padding()
}
