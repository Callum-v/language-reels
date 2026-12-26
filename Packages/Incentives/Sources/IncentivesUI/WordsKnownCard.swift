import SwiftUI
import IncentivesCore

struct WordsKnownCard: View {
    @Environment(IncentivesStore.self) private var store

    var body: some View {
        let deck = store.state.deck
        let next = store.engine.nextMilestone
        let previous = Milestones.reached(deck.wordsKnown)?.words ?? 0
        IncentiveCard(title: "Words known", symbol: "brain.head.profile", tint: .pink) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(deck.wordsKnown)")
                    .font(.system(size: 40, weight: .heavy, design: .rounded))
                    .foregroundStyle(Color.pink.gradient)
                Text("known").foregroundStyle(.secondary)
                Spacer()
                Text("\(deck.totalCards - deck.wordsKnown) learning").font(.subheadline).foregroundStyle(.secondary)
            }
            if let next {
                let span = Double(max(1, next.words - previous))
                ProgressBar(fraction: Double(deck.wordsKnown - previous) / span, tint: .pink)
                Text("Next: **\(next.words) words**. \(next.meaning)")
                    .font(.subheadline)
            } else {
                Text("You've passed every milestone. 了不起 (liǎobuqǐ)!").font(.subheadline)
            }
            Text("A word counts as known once you'd remember it for 3+ weeks.")
                .font(.caption).foregroundStyle(.tertiary)
        }
    }
}

#Preview {
    WordsKnownCard().environment(IncentivesStore.preview()).padding()
}
