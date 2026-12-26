#if canImport(OnboardingUI) && canImport(OnboardingCore)
import SwiftUI
import OnboardingCore
import OnboardingUI
import IncentivesUI

/// First-launch flow from the Onboarding package. On finish it applies the daily goal,
/// seeds the deck with the kept starter words, queues the recommended first reel
/// (via the same `playClipID` hook Discover uses) and sets `didOnboard`.
struct PackageOnboardingView: View {
    @Environment(ClipLibrary.self) private var library
    @Environment(DeckStore.self) private var deck
    @Environment(ProgressStore.self) private var progress
    @Environment(IncentivesStore.self) private var incentives
    @AppStorage("didOnboard") private var didOnboard = false
    @AppStorage("onboardGoalXP") private var goalXP = 50

    /// RootView's `feedPlayClipID`; FeedView plays it next and clears it.
    @Binding var playClipID: String?

    init(playClipID: Binding<String?> = .constant(nil)) {
        _playClipID = playClipID
    }

    var body: some View {
        OnboardingUI.OnboardingView(clips: candidates, onFinish: finish)
            // Clips load async; rebuild the flow once if they arrive after it appears.
            .id(library.clips.isEmpty)
    }

    private var candidates: [ClipCandidate] {
        library.clips.map { clip in
            var seen = Set<String>()
            let words = clip.segments.flatMap(\.words)
                .filter { !$0.isPunctuation }
                .map(\.hanzi)
                .filter { seen.insert($0).inserted }
            return ClipCandidate(id: clip.id, title: clip.title, level: clip.level,
                                 duration: clip.duration, words: words)
        }
    }

    private func finish(_ c: OnboardingCompletion) {
        let xp = c.result.dailyGoal.xp
        goalXP = xp
        // Reels are picked at this level.
        UserDefaults.standard.set(Placement.allCases.firstIndex(of: c.result.placement) ?? 0, forKey: ReelLevel.key)
        progress.dailyGoalXP = xp          // as the old OnboardingView did
        incentives.setDailyGoal(xp: xp)    // explicit, in case onGoalChange isn't wired yet

        for w in c.result.starterWords {
            let word = Word(hanzi: w.hanzi, pinyin: w.pinyin, english: w.english,
                            start: nil, end: nil, hsk: w.hsk, punct: nil)
            deck.add(word: word, segment: nil, clip: nil)
        }

        if c.nextAction == .watchFirstReel, let id = c.firstReel?.clip.id {
            playClipID = id
        }
        withAnimation(.easeInOut(duration: 0.35)) { didOnboard = true }
    }
}
#endif
