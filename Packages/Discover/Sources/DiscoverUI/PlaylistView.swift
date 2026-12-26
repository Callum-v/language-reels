#if canImport(SwiftUI)
import SwiftUI
import DiscoverCore

extension ComprehensionBand {
    var color: Color {
        switch self {
        case .sweetSpot: DiscoverTheme.jade
        case .stretch: DiscoverTheme.accent2
        case .easy: Color(red: 0.55, green: 0.65, blue: 1.0)
        case .tooHard: DiscoverTheme.accent
        }
    }
}

/// Animated coverage ring: how much of the clip the learner understands.
struct CoverageRing: View {
    let coverage: Double
    let color: Color
    var size: CGFloat = 54
    @State private var shown = 0.0

    var body: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.08), lineWidth: 6)
            Circle()
                .trim(from: 0, to: shown)
                .stroke(AngularGradient(colors: [color.opacity(0.6), color], center: .center),
                        style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(Int((coverage * 100).rounded()))%")
                .font(.caption.weight(.bold).monospacedDigit())
        }
        .frame(width: size, height: size)
        .onAppear { withAnimation(.easeOut(duration: 0.9)) { shown = coverage } }
        .onChange(of: coverage) { _, v in withAnimation(DiscoverTheme.spring) { shown = v } }
    }
}

struct PlaylistRow: View {
    let score: ComprehensionScore
    var body: some View {
        HStack(spacing: 14) {
            CoverageRing(coverage: score.coverage, color: score.band.color)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(score.clip.title).font(.headline).lineLimit(1)
                    if let zh = score.clip.titleZh { Text(zh).font(.subheadline).foregroundStyle(.secondary).lineLimit(1) }
                }
                HStack(spacing: 6) {
                    Pill(text: score.band.title, color: score.band.color)
                    Text(score.unknownWords.isEmpty ? "No new words"
                         : "\(score.unknownWords.count) new: " + score.unknownWords.prefix(3).joined(separator: " "))
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "play.fill")
                .font(.footnote.weight(.bold))
                .frame(width: 34, height: 34)
                .background(score.band.color.opacity(0.18), in: Circle())
                .foregroundStyle(score.band.color)
        }
        .glassCard(padding: 14)
    }
}

/// Every clip, ordered by comprehensible input, grouped by band.
public struct PlaylistView: View {
    var store: DiscoverStore
    var actions: DiscoverActions

    public init(store: DiscoverStore, actions: DiscoverActions) { self.store = store; self.actions = actions }

    public var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12, pinnedViews: []) {
                Text("Clips you can mostly follow come first. Aim for the sweet spot: 85 to 98% of words known.")
                    .font(.subheadline).foregroundStyle(.secondary)
                ForEach(ComprehensionBand.allCases, id: \.self) { band in
                    let items = store.playlist.filter { $0.band == band }
                    if !items.isEmpty {
                        SectionHeader(title: band.title, subtitle: "\(items.count) clip\(items.count == 1 ? "" : "s")")
                            .padding(.top, 8)
                        ForEach(items) { s in
                            Button { actions.playClip(s.id) } label: { PlaylistRow(score: s) }
                                .buttonStyle(PressableStyle())
                        }
                    }
                }
            }
            .padding()
        }
        .background(DiscoverTheme.background)
        .navigationTitle("Smart playlist")
    }
}
#endif
