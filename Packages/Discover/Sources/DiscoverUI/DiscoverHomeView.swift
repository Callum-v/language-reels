#if canImport(SwiftUI)
import SwiftUI
import DiscoverCore

/// The Discover tab: word of the day, sweet-spot reels, words that unlock more reels,
/// latest mined sentences, and a stroke-order explorer.
public struct DiscoverHomeView: View {
    var store: DiscoverStore
    var actions: DiscoverActions
    @State private var studyWord: String?
    @State private var lookup = ""

    public init(store: DiscoverStore, actions: DiscoverActions) { self.store = store; self.actions = actions }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    if let w = store.wordOfTheDay {
                        WordOfTheDayCard(word: w, isInDeck: store.isInDeck(w.hanzi), actions: actions, strokes: store.strokes)
                    }
                    reelsSection
                    if !store.unlockWords.isEmpty { unlockSection }
                    sentencesSection
                    strokesSection
                    credits
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .background(DiscoverTheme.background)
            .navigationTitle("Discover")
            .sheet(item: Binding(get: { studyWord.map(StudyItem.init) }, set: { studyWord = $0?.id })) { item in
                CharacterStudySheet(word: item.id, speak: actions.speak)
            }
        }
        .preferredColorScheme(.dark)
    }

    private struct StudyItem: Identifiable { let id: String }

    private var reelsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                SectionHeader(title: "Up next for you", subtitle: "Reels ranked by how much you'll understand")
                NavigationLink("See all") { PlaylistView(store: store, actions: actions) }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(DiscoverTheme.accent2)
            }
            ScrollView(.horizontal) {
                HStack(spacing: 14) {
                    ForEach(store.playlist.prefix(8)) { s in
                        Button { actions.playClip(s.id) } label: { ReelTile(score: s) }
                            .buttonStyle(PressableStyle())
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollIndicators(.hidden)
            .contentMargins(.horizontal, 0)
        }
    }

    private var unlockSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Learn these to unlock more reels", subtitle: "Words that appear across clips just out of reach")
            FlowLayout(spacing: 8) {
                ForEach(store.unlockWords, id: \.self) { w in
                    Button { studyWord = w } label: {
                        Text(w).font(.system(.title3, design: .serif).weight(.semibold))
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(.white.opacity(0.07), in: Capsule())
                            .overlay(Capsule().strokeBorder(DiscoverTheme.jade.opacity(0.4)))
                    }
                    .buttonStyle(PressableStyle())
                }
            }
        }
    }

    private var sentencesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                SectionHeader(title: "Sentence bank", subtitle: "\(store.bank.count) saved from your reels")
                NavigationLink("Open") { SentenceBankView(store: store, actions: actions) }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(DiscoverTheme.accent2)
            }
            if store.bank.isEmpty {
                Text("Add a word from a reel and the sentence you heard it in is saved here.")
                    .font(.subheadline).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassCard()
            } else {
                ForEach(store.bank.sentences.prefix(3)) { SentenceRow(sentence: $0, actions: actions) }
            }
        }
    }

    private var strokesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Stroke order", subtitle: "Watch any character being written")
            HStack {
                Image(systemName: "pencil.and.scribble").foregroundStyle(.secondary)
                TextField("Type or paste hanzi", text: $lookup)
                    .onSubmit { if !lookup.isEmpty { studyWord = lookup } }
                if !lookup.isEmpty {
                    Button("Show") { studyWord = lookup }.fontWeight(.semibold).foregroundStyle(DiscoverTheme.accent2)
                }
            }
            .glassCard(padding: 14)
            if let w = store.wordOfTheDay?.hanzi, let first = store.strokes.strokes(forWord: w).first {
                StrokeOrderView(strokes: first)
                    .frame(maxWidth: 260)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var credits: some View {
        Text("Stroke data: Make Me a Hanzi (Arphic Public License). Dictionary: CC-CEDICT (CC BY-SA 4.0).")
            .font(.caption2).foregroundStyle(.tertiary)
            .frame(maxWidth: .infinity)
    }
}

/// Tall reel card in the "Up next" carousel.
struct ReelTile: View {
    let score: ComprehensionScore
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Pill(text: score.band.title, color: score.band.color)
                Spacer()
                CoverageRing(coverage: score.coverage, color: score.band.color, size: 40)
            }
            Spacer(minLength: 0)
            if let zh = score.clip.titleZh {
                Text(zh).font(.system(.title2, design: .serif).weight(.bold)).lineLimit(1)
            }
            Text(score.clip.title).font(.subheadline.weight(.medium)).foregroundStyle(.secondary).lineLimit(2)
            Text(score.unknownWords.isEmpty ? "All words known" : "\(score.unknownWords.count) new words")
                .font(.caption).foregroundStyle(.tertiary)
        }
        .padding(16)
        .frame(width: 170, height: 210, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(LinearGradient(colors: [score.band.color.opacity(0.28), .white.opacity(0.04)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
        }
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(.white.opacity(0.12)))
        .foregroundStyle(.primary)
    }
}

/// Wraps chips onto multiple lines.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0,
                      height: rows.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(rows.count - 1, 0)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for i in row.indices {
                let s = subviews[i].sizeThatFits(.unspecified)
                subviews[i].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
                x += s.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row { var indices: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = [Row()]
        for i in subviews.indices {
            let s = subviews[i].sizeThatFits(.unspecified)
            if !rows[rows.count - 1].indices.isEmpty && rows[rows.count - 1].width + spacing + s.width > width {
                rows.append(Row())
            }
            var r = rows[rows.count - 1]
            r.width += (r.indices.isEmpty ? 0 : spacing) + s.width
            r.height = max(r.height, s.height)
            r.indices.append(i)
            rows[rows.count - 1] = r
        }
        return rows.filter { !$0.indices.isEmpty }
    }
}
#endif
