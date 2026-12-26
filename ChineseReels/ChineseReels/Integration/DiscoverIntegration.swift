import SwiftUI
import DiscoverCore
import DiscoverUI
import IncentivesCore
import IncentivesUI

/// Root tabs, so other tabs (Discover) can switch to the feed.
enum AppTab: Hashable {
    case feed, study, cards, discover, progress
}

/// The Discover tab: word of the day, smart playlist, sentence bank, stroke order.
/// Uses the single DiscoverStore created in ChineseReelsApp and keeps it fed with deck state.
struct DiscoverTabView: View {
    @Binding var selectedTab: AppTab
    @Binding var playClipID: String?
    @Environment(DiscoverStore.self) private var discover
    @Environment(DeckStore.self) private var deck
    @Environment(ClipLibrary.self) private var library
    @Environment(ProgressStore.self) private var progress
    @Environment(IncentivesStore.self) private var incentives

    var body: some View {
        DiscoverHomeView(store: discover, actions: actions)
            .task { syncDiscover() }
            .onChange(of: deck.cards.count) { syncDiscover() }
            .onChange(of: library.clips.count) { syncDiscover() }
    }

    private var actions: DiscoverActions {
        DiscoverActions(
            speak: { Speaker.shared.speak($0) },
            addWord: { w in addWord(w) },
            // FeedView owns its own clip order; switching tab is the supported jump for now.
            playClip: { id in playClipID = id; selectedTab = .feed }
        )
    }

    private func addWord(_ w: HSKWord) -> Bool {
        let appWord = Word(hanzi: w.hanzi, pinyin: w.pinyin, english: w.english,
                           start: nil, end: nil, hsk: w.level, punct: nil)
        let isNewEver = !deck.hasEverAdded(w.hanzi)
        let added = deck.add(word: appWord, segment: nil, clip: nil)
        if added && isNewEver {
            progress.award(.wordAdded)
            incentives.record(.wordAdded(hanzi: w.hanzi))
        }
        if added { syncDiscover() }
        return added
    }

    private func syncDiscover() {
        DiscoverIntegration.update(discover, deck: deck, library: library, progress: progress)
    }
}

enum DiscoverIntegration {
    /// Pushes known/learning words and the clip library into the Discover store.
    @MainActor
    static func update(_ discover: DiscoverStore, deck: DeckStore, library: ClipLibrary, progress: ProgressStore) {
        let clips = library.clips.map { c in
            PlaylistClip(id: c.id, title: c.title, titleZh: c.titleZh, level: c.level, duration: c.duration,
                         tokens: c.segments.flatMap(\.words).filter { !$0.isPunctuation }.map(\.hanzi))
        }
        let known = Set(deck.cards.filter(\.isMature).map(\.hanzi))
        let learning = Set(deck.cards.map(\.hanzi)).subtracting(known)
        discover.update(known: known, learning: learning, clips: clips, watched: progress.clipsWatched)
    }
}
