import SwiftUI
import Observation
import OnboardingCore

/// What the host app gets back when onboarding ends.
public struct OnboardingCompletion: Sendable {
    public enum NextAction: Sendable { case watchFirstReel, browseFeed }
    public let result: OnboardingResult
    /// The recommended first reel (nil if the app passed no clips).
    public let firstReel: FirstReelPick?
    public let nextAction: NextAction
}

/// Observable wrapper around the pure `OnboardingFlow`. Every screen reads and writes through it.
@MainActor
@Observable
public final class OnboardingModel {
    public var flow = OnboardingFlow()
    /// Direction of the last navigation, for the slide transition.
    public private(set) var movingForward = true

    public let drill: [DrillQuestion]
    public let wordQuestions: [WordQuestion]
    public let clips: [ClipCandidate]

    let onFinish: (OnboardingCompletion) -> Void

    public init(clips: [ClipCandidate] = [], seed: UInt64 = UInt64.random(in: 1...UInt64.max),
                onFinish: @escaping (OnboardingCompletion) -> Void = { _ in }) {
        self.clips = clips
        self.drill = DrillBuilder.mixedDrill(seed: seed)
        self.wordQuestions = QuizBuilder.wordQuestions(optionCount: 3, seed: seed)
        self.onFinish = onFinish
    }

    public var step: OnboardingStep { flow.step }

    /// Best first reel for the words the learner kept.
    public var firstReel: FirstReelPick? {
        FirstReelRecommender.pick(from: clips, known: flow.keptWords.map(\.hanzi), placement: flow.placement ?? .zero)
    }

    public func next() {
        movingForward = true
        withAnimation(OBTheme.spring) { _ = flow.advance() }
    }

    public func back() {
        movingForward = false
        OBHaptics.soft()
        withAnimation(OBTheme.spring) { _ = flow.back() }
    }

    public func skipPrimer() {
        movingForward = true
        OBHaptics.tap()
        withAnimation(OBTheme.spring) { flow.skipPrimer() }
    }

    public func finish(_ action: OnboardingCompletion.NextAction) {
        OBSpeaker.shared.stop()
        OBHaptics.success()
        onFinish(OnboardingCompletion(result: flow.result(), firstReel: firstReel, nextAction: action))
    }

    /// Preview instance with sample clips.
    public static func preview(at step: OnboardingStep = .welcome) -> OnboardingModel {
        let m = OnboardingModel(clips: [
            ClipCandidate(id: "sample-01", title: "Saying hello", level: 1, duration: 13, words: ["你好", "你", "好", "吗"]),
            ClipCandidate(id: "sample-02", title: "Counting", level: 1, duration: 18, words: ["一", "二", "三", "五", "十"]),
        ], seed: 1)
        m.flow.placement = .zero
        m.flow.toggle(.media)
        m.flow.dailyGoal = .regular
        Tone.full.forEach { m.flow.markHeard($0) }
        while m.flow.step < step, m.flow.advance() {}
        return m
    }
}

/// The whole onboarding flow. Present it full screen; it calls `onFinish` once.
///
///     OnboardingView(clips: candidates) { completion in ... }
public struct OnboardingView: View {
    @State private var model: OnboardingModel

    public init(clips: [ClipCandidate] = [], onFinish: @escaping (OnboardingCompletion) -> Void) {
        _model = State(initialValue: OnboardingModel(clips: clips, onFinish: onFinish))
    }

    /// For previews and tests.
    public init(model: OnboardingModel) { _model = State(initialValue: model) }

    public var body: some View {
        ZStack {
            OBBackground(glow: glow)
            VStack(spacing: 0) {
                if model.step.showsProgress { topBar.transition(.opacity) }
                stepView
                    .id(model.step)
                    .transition(.asymmetric(
                        insertion: .move(edge: model.movingForward ? .trailing : .leading).combined(with: .opacity),
                        removal: .move(edge: model.movingForward ? .leading : .trailing).combined(with: .opacity)))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .preferredColorScheme(.dark)
        .sensoryFeedback(.impact(flexibility: .soft), trigger: model.step)
    }

    private var glow: Color {
        switch model.step {
        case .tones, .toneDrill: OBTheme.tone(.third)
        case .handoff: OBTheme.gold
        default: OBTheme.accent
        }
    }

    private var topBar: some View {
        HStack(spacing: OBTheme.s3) {
            Button(action: model.back) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(OBTheme.textSecondary)
                    .frame(width: 36, height: 36)
                    .background(OBTheme.surface, in: Circle())
            }
            .opacity(model.flow.canGoBack ? 1 : 0)
            .disabled(!model.flow.canGoBack)
            .accessibilityLabel("Back")

            OBProgressBar(model.flow.progress)

            if OnboardingStep.primerSteps.contains(model.step) {
                Button("Skip", action: model.skipPrimer)
                    .buttonStyle(OBGhostButtonStyle())
                    .accessibilityHint("Skip the pinyin and tone lessons")
            } else {
                Color.clear.frame(width: 36, height: 36)
            }
        }
        .padding(.horizontal, OBTheme.s4)
        .padding(.top, OBTheme.s2)
    }

    @ViewBuilder private var stepView: some View {
        switch model.step {
        case .welcome: WelcomeStep(model: model)
        case .placement: PlacementStep(model: model)
        case .motivation: MotivationStep(model: model)
        case .dailyGoal: DailyGoalStep(model: model)
        case .pinyinIntro: PinyinIntroStep(model: model)
        case .tones: TonesStep(model: model)
        case .toneDrill: ToneDrillStep(model: model)
        case .starterDeck: StarterDeckStep(model: model)
        case .wordQuiz: WordQuizStep(model: model)
        case .handoff: HandoffStep(model: model)
        }
    }
}

#Preview("Onboarding") {
    OnboardingView(model: .preview())
}
