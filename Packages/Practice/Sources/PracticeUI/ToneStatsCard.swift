import SwiftUI
import PracticeCore

/// Per-tone accuracy: contour, bar, attempts, and the pair you confuse most.
struct ToneStatsCard: View {
    let stats: ToneStats

    @State private var appeared = false

    private var hasAttempts: Bool { stats.overallAccuracy != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Label("Tone accuracy", systemImage: "chart.bar.fill")
                    .font(.headline)
                    .foregroundStyle(PracticeTheme.textPrimary)
                Spacer()
                if let overall = stats.overallAccuracy {
                    Text("\(Self.percent(overall)) overall")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(PracticeTheme.textSecondary)
                }
            }

            if hasAttempts {
                VStack(spacing: 12) {
                    ForEach(Array(Tone.full.enumerated()), id: \.element) { index, tone in
                        row(tone, index: index)
                    }
                }
                caption
            } else {
                emptyState
            }
        }
        .padding(18)
        .glassCard()
        .onAppear { appeared = true }
    }

    private func row(_ tone: Tone, index: Int) -> some View {
        let color = PracticeTheme.color(tone)
        let accuracy = stats.accuracy(tone)
        let attempts = stats.attempts(tone)
        return HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(color.opacity(0.14))
                ToneContourView(tone: tone, color: color, lineWidth: 2.5)
                    .padding(8)
            }
            .frame(width: 44, height: 34)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(tone.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(PracticeTheme.textPrimary)
                    Spacer()
                    Text(accuracy.map(Self.percent) ?? "—")
                        .font(.subheadline.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(accuracy == nil ? PracticeTheme.textSecondary : color)
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.08))
                        Capsule()
                            .fill(LinearGradient(colors: [color.opacity(0.7), color], startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(0, geo.size.width * CGFloat(appeared ? (accuracy ?? 0) : 0)))
                            .animation(PracticeTheme.spring.delay(0.1 + Double(index) * 0.08), value: appeared)
                    }
                }
                .frame(height: 6)
                Text(attempts == 1 ? "1 attempt" : "\(attempts) attempts")
                    .font(.caption2)
                    .foregroundStyle(PracticeTheme.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var caption: some View {
        if let pair = stats.worstPair {
            HStack(spacing: 8) {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(PracticeTheme.almost)
                Text("You mix up \(Self.ordinal(pair.0)) and \(Self.ordinal(pair.1)) tones most")
                    .font(.footnote)
                    .foregroundStyle(PracticeTheme.textSecondary)
            }
            .padding(.top, 2)
        } else {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(PracticeTheme.correct)
                Text("No tone mix-ups yet. Keep it up!")
                    .font(.footnote)
                    .foregroundStyle(PracticeTheme.textSecondary)
            }
            .padding(.top, 2)
        }
    }

    private var emptyState: some View {
        HStack(spacing: 14) {
            HStack(spacing: 6) {
                ForEach(Tone.full, id: \.self) { tone in
                    ToneContourView(tone: tone, color: PracticeTheme.color(tone).opacity(0.6), lineWidth: 2)
                        .frame(width: 22, height: 18)
                }
            }
            Text("Play the Tone Trainer to see how you hear each tone.")
                .font(.footnote)
                .foregroundStyle(PracticeTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    static func percent(_ value: Double) -> String { "\(Int((value * 100).rounded()))%" }

    static func ordinal(_ tone: Tone) -> String {
        switch tone {
        case .first: return "1st"
        case .second: return "2nd"
        case .third: return "3rd"
        case .fourth: return "4th"
        case .neutral: return "neutral"
        }
    }
}

#if DEBUG
private func previewToneStats() -> ToneStats {
    var stats = ToneStats()
    for _ in 0..<8 { stats.record(asked: .first, picked: .first) }
    for _ in 0..<5 { stats.record(asked: .second, picked: .second) }
    for _ in 0..<3 { stats.record(asked: .second, picked: .third) }
    for _ in 0..<4 { stats.record(asked: .third, picked: .third) }
    for _ in 0..<2 { stats.record(asked: .third, picked: .second) }
    for _ in 0..<6 { stats.record(asked: .fourth, picked: .fourth) }
    return stats
}

#Preview("Tone stats") {
    VStack(spacing: 16) {
        ToneStatsCard(stats: previewToneStats())
        ToneStatsCard(stats: ToneStats())
    }
    .padding()
    .background(PracticeTheme.background)
    .preferredColorScheme(.dark)
}
#endif
