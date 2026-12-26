import SwiftUI
import DiscoverUI

struct CardListView: View {
    @Environment(DeckStore.self) private var deck
    @Environment(DiscoverStore.self) private var discover
    @State private var search = ""

    private var filtered: [Card] {
        let sorted = deck.cards.sorted { $0.addedAt > $1.addedAt }
        guard !search.isEmpty else { return sorted }
        let q = search.lowercased()
        return sorted.filter {
            $0.hanzi.contains(search) || $0.pinyin.lowercased().contains(q) || $0.english.lowercased().contains(q)
        }
    }

    var body: some View {
        List {
            ForEach(filtered) { card in
                HStack(spacing: Theme.s3) {
                    Text(card.hanzi)
                        .font(Theme.hanzi(28))
                        .foregroundStyle(Theme.textPrimary)
                        .frame(minWidth: 64, alignment: .leading)
                    VStack(alignment: .leading, spacing: 2) {
                        ToneText(pinyin: card.pinyin, size: 15)
                        Text(card.english)
                            .font(Theme.caption)
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    stateBadge(card)
                }
                .padding(.vertical, 4)
                .contentShape(Rectangle())
                .onTapGesture {
                    Haptics.select()
                    Speaker.shared.speak(card.hanzi)
                }
                .listRowBackground(Theme.surface)
                .listRowSeparatorTint(Theme.stroke)
            }
            .onDelete { idx in
                let items = idx.map { filtered[$0].hanzi }
                for h in items { deck.remove(h); discover.unlink(word: h) }
            }
        }
        .scrollContentBackground(.hidden)
        .screenBackground()
        .searchable(text: $search, prompt: "Hanzi, pinyin or English")
        .navigationTitle("All cards")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .overlay {
            if filtered.isEmpty { ContentUnavailableView.search(text: search) }
        }
    }

    private func badgeInfo(_ card: Card) -> (text: String, color: Color) {
        if card.isMature { return ("Known", .green) }
        switch card.state {
        case .new: return ("New", .blue)
        case .learning, .relearning: return ("Learning", .orange)
        case .review: return ("Review", .teal)
        }
    }

    private func stateBadge(_ card: Card) -> some View {
        let info = badgeInfo(card)
        let color = info.color
        return Text(info.text)
            .font(.caption.bold())
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(Capsule().fill(color.opacity(0.18)))
            .foregroundStyle(color)
    }
}
