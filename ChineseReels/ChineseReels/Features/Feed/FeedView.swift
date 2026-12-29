import SwiftUI
import AVFoundation
import StudyCore
import IncentivesUI

/// One slot in the endless feed. The same clip comes round again, so the slot id
/// combines the clip id with a running number to stay unique for ForEach / scrollPosition.
struct FeedItem: Identifiable, Hashable {
    let clip: Clip
    let loop: Int
    var id: String { "\(clip.id)#\(loop)" }
}

/// TikTok-style vertical paging feed of clips. Endless: after every swipe `FeedHistory`
/// picks the reels to come from what the learner knows, watches and skips.
struct FeedView: View {
    @Environment(ClipLibrary.self) private var library
    @Environment(DeckStore.self) private var deck
    @Environment(IncentivesStore.self) private var incentives
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("didOnboard") private var didOnboard = false
    /// Last reel watched; Practice uses it for the Clip Quiz.
    @AppStorage("lastClipID") private var lastClipID = ""
    /// Set to a clip id (e.g. from a Discover tab) to play that clip next; reset to nil once handled.
    @Binding private var playClipID: String?
    /// The visible slot's `FeedItem.id`.
    @State private var activeID: String?
    @State private var items: [FeedItem] = []
    @State private var nextLoop = 1
    /// Negative numbers for clips inserted by a jump, so their slot ids never collide.
    @State private var nextJumpLoop = -1
    @State private var isVisible = false
    @State private var pool = ReelPlayerPool()
    @State private var history = FeedHistory()
    /// "You knew 7 of 9 words", for the visible reel.
    @State private var knew: String?
    /// Clip ids shown so far; when few unseen clips remain the next manifest shard is fetched.
    @State private var seen: Set<String> = []

    /// Reels picked ahead, enough to skip through quickly.
    private static let planned = 5
    /// Player models are kept (without AVPlayers) this many slots either side of the visible one.
    private static let modelRadius = 8
    /// Fetch the next manifest shard when this many unseen clips (or fewer) remain.
    private static let prefetchThreshold = 5

    init(playClipID: Binding<String?> = .constant(nil)) {
        _playClipID = playClipID
    }

    /// Only play while the feed is on screen, onboarding is done and the app is in front.
    private var canPlay: Bool { isVisible && didOnboard && scenePhase == .active }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()

            if library.clips.isEmpty {
                if library.isLoading {
                    loadingState
                } else {
                    emptyState
                }
            } else {
                ScrollView(.vertical) {
                    LazyVStack(spacing: 0) {
                        ForEach(items) { item in
                            ReelView(clip: item.clip,
                                     isActive: canPlay && activeID == item.id,
                                     model: pool.model(for: item.id),
                                     win: activeID == item.id ? win : nil)
                                .containerRelativeFrame([.horizontal, .vertical])
                                .id(item.id)
                                .scrollTransition(.animated(.snappy), axis: .vertical) { content, phase in
                                    content
                                        .scaleEffect(phase.isIdentity ? 1 : 0.94)
                                        .opacity(phase.isIdentity ? 1 : 0.55)
                                }
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.paging)
                .sensoryFeedback(.selection, trigger: activeID)
                .scrollPosition(id: $activeID)
                .scrollIndicators(.hidden)
                .ignoresSafeArea(edges: .top)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            isVisible = true
            Self.configureAudioSession()
            syncLearner()
            if items.isEmpty { resetItems(keeping: nil) } else { replan() }
            countKnown()
            handleJump()
            updatePool()
        }
        .onDisappear {
            isVisible = false
            pool.pauseAll()
        }
        .onChange(of: canPlay) { if !canPlay { record(activeID, swiped: false) } }
        .onChange(of: scenePhase) { _, phase in if phase == .background { incentives.upNext = upNext?.title } }
        .onChange(of: didOnboard) {   // now their level is known
            resetItems(keeping: nil)
            countKnown()
            updatePool()
        }
        .onChange(of: deck.cards) {
            history.cards = deck.cards
            replan()
            updatePool()
        }
        .onChange(of: activeID) { oldID, _ in
            record(oldID, swiped: true)
            // The reel the user just scrolled past counts as watched for Practice's Clip Quiz.
            if let oldID, let prev = items.first(where: { $0.id == oldID }) { lastClipID = prev.clip.id }
            countKnown()
            replan()
            updatePool()
            requestMoreIfNeeded()
        }
        .onChange(of: library.clips) { old, new in
            // Next shard arrived (old clips are a prefix): pick from them too, without a reset.
            if !old.isEmpty, new.count > old.count, zip(old, new).allSatisfy({ $0.id == $1.id }) {
                replan()
                updatePool()
                return
            }
            // Manifest (re)loaded: start again from the new clips, staying on the same clip if possible.
            let current = items.first(where: { $0.id == activeID })?.clip.id
            resetItems(keeping: current)
            countKnown()
            updatePool()
        }
        .onChange(of: playClipID) { _, _ in handleJump() }
    }

    // MARK: Endless feed

    private func resetItems(keeping clipID: String?) {
        items = clipID.flatMap(library.clip).map { [slot($0)] } ?? []
        activeID = items.first?.id
        replan()
        if activeID == nil { activeID = items.first?.id }
    }

    private func slot(_ clip: Clip) -> FeedItem {
        defer { nextLoop += 1 }
        return FeedItem(clip: clip, loop: nextLoop)
    }

    /// Picks the reels after the next one again, for what the learner knows and likes now.
    /// The next one stays: it is already loaded, and its swipe may have begun.
    private func replan() {
        let index = items.firstIndex { $0.id == activeID } ?? 0
        items.removeSubrange(min(index + 2, items.count)...)
        items += history.next(Self.planned, from: library.clips, after: items[index...].map(\.clip),
                              before: items[..<index].suffix(3).map(\.clip)).map(slot)
    }

    /// Notes how long a reel was watched: skipped, left halfway, finished or watched again.
    private func record(_ id: String?, swiped: Bool) {
        guard let id, let item = items.first(where: { $0.id == id }) else { return }
        let view = pool.model(for: id).takeView()
        history.record(item.clip, seconds: view.seconds, length: view.length, swiped: swiped)
    }

    /// Takes over the words ticked off in Study and the deck.
    private func syncLearner() {
        let learned = UserDefaultsProgressStorage().load().learnedRanks
        history.studied = Set(StudyIntegration.library.words.filter { learned.contains($0.rank) }.map(\.hanzi))
        history.cards = deck.cards
    }

    /// The reel after the visible one.
    private var upNext: Clip? {
        guard let index = items.firstIndex(where: { $0.id == activeID }), index + 1 < items.count else { return nil }
        return items[index + 1].clip
    }

    /// The small win once a reel has played, and a reason to swipe: how many of its words the next one says again.
    private var win: String? {
        guard let knew, let clip = items.first(where: { $0.id == activeID })?.clip, let upNext else { return knew }
        let again = ReelPicker.Reel(clip).words.intersection(ReelPicker.Reel(upNext).words).count
        return again == 0 ? knew : knew + " · \(again) again next"
    }

    /// How much of the visible reel they knew before it.
    private func countKnown() {
        guard let clip = items.first(where: { $0.id == activeID })?.clip else { return }
        let (known, all) = history.known(in: clip, of: library.clips)
        knew = all == 0 ? nil : known == 0 ? "\(all) new words" : known == all ? "You knew all \(all) words" : "You knew \(known) of \(all) words"
    }

    /// Mark the visible clip seen; fetch the next shard when the unseen pool runs low.
    private func requestMoreIfNeeded() {
        if let id = items.first(where: { $0.id == activeID })?.clip.id { seen.insert(id) }
        guard library.nextShardURL != nil else { return }
        let unseen = library.clips.lazy.filter { !seen.contains($0.id) }.count
        if unseen <= Self.prefetchThreshold { Task { await library.loadMore() } }
    }

    /// Play `playClipID` next: insert it right after the visible reel and scroll to it.
    private func handleJump() {
        guard let clipID = playClipID else { return }
        playClipID = nil
        guard let clip = library.clip(id: clipID) else { return }
        if items.first(where: { $0.id == activeID })?.clip.id == clipID { return }
        let index = items.firstIndex(where: { $0.id == activeID }).map { $0 + 1 } ?? 0
        let item = FeedItem(clip: clip, loop: nextJumpLoop)
        nextJumpLoop -= 1
        items.insert(item, at: min(index, items.count))
        withAnimation(.snappy) { activeID = item.id }
    }

    /// Keep players for the previous, current and next reel; free the rest.
    private func updatePool() {
        guard !items.isEmpty else { return }
        let i = items.firstIndex(where: { $0.id == activeID }) ?? 0
        let lo = max(0, i - 1), hi = min(items.count - 1, i + 1)
        let window = items[lo...hi].map { (key: $0.id, clip: $0.clip) }
        let mlo = max(0, i - Self.modelRadius), mhi = min(items.count - 1, i + Self.modelRadius)
        pool.retain(window: window, keepModels: Set(items[mlo...mhi].map(\.id)))
    }

    private var loadingState: some View {
        VStack(alignment: .leading, spacing: Theme.s4) {
            Spacer()
            SkeletonBlock(height: 28, radius: 10).frame(width: 180)
            SkeletonBlock(height: 18, radius: 8).frame(width: 120)
            SkeletonBlock(height: 120, radius: Theme.radius)
        }
        .padding(Theme.s4)
        .padding(.bottom, 80)
        .shimmer()
        .accessibilityLabel("Loading reels")
    }

    private var emptyState: some View {
        EmptyStateView(
            symbol: "film.stack",
            title: "No reels yet",
            message: library.errorMessage ?? "Add clips to manifest.json or set a manifest URL in Progress → Settings.",
            actionTitle: "Try again"
        ) {
            Task { await library.load() }
        }
    }

    static func configureAudioSession() {
        // Configured on a background queue (see AudioSession) to keep it off the main thread.
        AudioSession.configureForVideoPlayback()
    }
}
