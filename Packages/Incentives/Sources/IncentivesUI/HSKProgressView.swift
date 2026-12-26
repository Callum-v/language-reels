import SwiftUI
import IncentivesCore

/// Known (solid) and learning (light) words for each HSK level, plus a rough level estimate.
public struct HSKProgressView: View {
    @Environment(IncentivesStore.self) private var store
    public init() {}

    public var body: some View {
        let progress = store.engine.hskProgress
        let estimate = store.engine.estimatedHSKLevel
        IncentiveCard(title: "HSK progress", symbol: "graduationcap.fill", tint: .red) {
            Text(estimate == 0 ? "Working toward HSK 1" : "Estimated level: HSK \(estimate)")
                .font(.subheadline.bold())
            ForEach(progress) { p in
                HStack(spacing: 10) {
                    Text("HSK \(p.level)")
                        .font(.caption.bold())
                        .frame(width: 44, alignment: .leading)
                    ProgressBar(fraction: p.fraction,
                                secondary: Double(p.learning) / Double(max(1, p.total)),
                                tint: hskColor(p.level), height: 8)
                    Text("\(p.known)/\(p.total)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 70, alignment: .trailing)
                    if p.isComplete {
                        Image(systemName: "checkmark.seal.fill").foregroundStyle(hskColor(p.level))
                    }
                }
            }
            Text("Light bar = words you're still learning. HSK level counts at 80% known.")
                .font(.caption).foregroundStyle(.tertiary)
        }
    }

    private func hskColor(_ level: Int) -> Color {
        [Color.green, .mint, .teal, .blue, .indigo, .red][max(0, min(5, level - 1))]
    }
}

#Preview {
    HSKProgressView().environment(IncentivesStore.preview()).padding()
}
