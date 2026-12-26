import SwiftUI
import AVFoundation

/// One slot in the endless feed. The same clip appears once per lap, so the slot id
/// combines the clip id with the lap number to stay unique for ForEach / scrollPosition.
struct FeedItem: Identifiable, Hashable {
    let clip: Clip
    let loop: Int
    var id: String { "\(clip.id)#\(loop)" }
}

/// TikTok-style vertical paging feed of clips. Endless: when the user nears the end, another
/// reshuffled lap of the library is appended (real clips first, no back-to-back repeats).
struct FeedView: View {
    @Environment(ClipLibrary.self) private var library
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
    /// Negative lap numbers for clips inserted by a jump, so their slot ids never collide.
    @State private var nextJumpLoop = -1
    @State private var isVisible = false
    @State private var pool = ReelPlayerPool()
    /// Clip ids shown so far; when few unseen clips remain the next manifest shard is fetched.
    @State private var seen: Set<String> = []

    /// Append a new lap when the visible reel is within this many slots of the end.
    private static let extendThreshold = 2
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
                                     model: pool.model(for: item.id))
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
            if items.isEmpty { resetItems(keeping: nil) }
            handleJump()
            updatePool()
        }
        .onDisappear {
            isVisible = false
            pool.pauseAll()
        }
        .onChange(of: activeID) { oldID, _ in
            // The reel the user just scrolled past counts as watched for Practice's Clip Quiz.
            if let oldID, let prev = items.first(where: { $0.id == oldID }) { lastClipID = prev.clip.id }
            extendIfNeeded()
            updatePool()
            requestMoreIfNeeded()
        }
        .onChange(of: library.clips) { old, new in
            // Next shard arrived (old clips are a prefix): slot the new clips in without a reset.
            if !old.isEmpty, new.count > old.count, zip(old, new).allSatisfy({ $0.id == $1.id }) {
                insertFresh(Array(new[old.count...]))
                updatePool()
                return
            }
            // Manifest (re)loaded: rebuild the laps from the new clips, staying on the same clip if possible.
            let current = items.first(where: { $0.id == activeID })?.clip.id
            resetItems(keeping: current)
            updatePool()
        }
        .onChange(of: playClipID) { _, _ in handleJump() }
    }

    // MARK: Endless feed

    /// Lap 0 is the library's curated order (real clips first, by level).
    private func resetItems(keeping clipID: String?) {
        let clips = library.clips
        items = clips.map { FeedItem(clip: $0, loop: 0) }
        nextLoop = 1
        if let clipID, let match = items.first(where: { $0.clip.id == clipID }) {
            activeID = match.id
        } else {
            activeID = items.first?.id
        }
        extendIfNeeded()
    }

    /// Append another reshuffled lap whenever the visible reel is near the end.
    private func extendIfNeeded() {
        guard !library.clips.isEmpty else { return }
        let index = items.firstIndex(where: { $0.id == activeID }) ?? 0
        while items.count - 1 - index <= Self.extendThreshold {
            let lap = library.reshuffled(avoidingFirst: items.last?.clip.id)
            guard !lap.isEmpty else { return }
            let loop = nextLoop
            nextLoop += 1
            items.append(contentsOf: lap.map { FeedItem(clip: $0, loop: loop) })
        }
    }

    /// New clips from a fetched shard go in right after the next reel (which is already preloaded).
    private func insertFresh(_ fresh: [Clip]) {
        let i = items.firstIndex(where: { $0.id == activeID }) ?? -1
        items.insert(contentsOf: fresh.map { FeedItem(clip: $0, loop: 0) }, at: min(i + 2, items.count))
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
