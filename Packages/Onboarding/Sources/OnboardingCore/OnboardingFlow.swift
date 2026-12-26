import Foundation

/// Every screen of onboarding, in order.
public enum OnboardingStep: Int, CaseIterable, Codable, Sendable, Comparable {
    case welcome          // brand hero + "Get started"
    case placement        // how much do you know already?
    case motivation       // why are you learning?
    case dailyGoal        // 5/10/15/20 min
    case pinyinIntro      // syllable = start + end + tone, tricky letters
    case tones            // explore 4 tones + neutral with the "ma" set
    case toneDrill        // mixed drill: single tones, minimal pairs, tone pairs
    case starterDeck      // swipe through 10 words with audio
    case wordQuiz         // quick meaning check
    case handoff          // summary + "Watch your first reel"

    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }

    /// Steps that teach (skippable as a block with "I know pinyin already").
    public static let primerSteps: Set<OnboardingStep> = [.pinyinIntro, .tones, .toneDrill]

    /// Shown in the top progress bar? (Not on welcome or handoff.)
    public var showsProgress: Bool { self != .welcome && self != .handoff }
}

/// What onboarding produced. The app uses it to seed the deck and the daily goal.
public struct OnboardingResult: Codable, Hashable, Sendable {
    public var placement: Placement
    public var motivations: [Motivation]
    public var dailyGoal: DailyGoal
    /// Starter words the learner kept (default: all ten). Add these to the flashcard deck.
    public var starterWords: [StarterWord]
    public var toneScore: QuizScore
    public var wordScore: QuizScore
    public var skippedPrimer: Bool
    public var completedAt: Date

    public init(placement: Placement, motivations: [Motivation], dailyGoal: DailyGoal, starterWords: [StarterWord],
                toneScore: QuizScore, wordScore: QuizScore, skippedPrimer: Bool, completedAt: Date) {
        self.placement = placement; self.motivations = motivations; self.dailyGoal = dailyGoal; self.starterWords = starterWords
        self.toneScore = toneScore; self.wordScore = wordScore
        self.skippedPrimer = skippedPrimer; self.completedAt = completedAt
    }
}

/// Pure state machine for the onboarding flow. The UI owns one of these and renders `step`.
public struct OnboardingFlow: Codable, Hashable, Sendable {
    public private(set) var step: OnboardingStep = .welcome
    public private(set) var history: [OnboardingStep] = []
    public var placement: Placement? = nil
    /// User override for the primer; nil means "follow the placement".
    public var wantsPrimer: Bool? = nil
    public var motivations: Set<Motivation> = []
    public var dailyGoal: DailyGoal? = nil
    /// Starter words the learner removed ("I already know this" / "not now").
    public var excludedWords: Set<String> = []
    /// Tones the learner has played at least once on the tones screen.
    public private(set) var tonesHeard: Set<Tone> = []
    public var toneScore = QuizScore()
    public var wordScore = QuizScore()
    public private(set) var skippedPrimer = false

    public init() {}

    // MARK: Gating

    /// Whether the primary button on the current step is enabled.
    public var canAdvance: Bool {
        switch step {
        case .placement: placement != nil
        case .motivation: !motivations.isEmpty
        case .dailyGoal: dailyGoal != nil
        case .tones: Tone.full.allSatisfy(tonesHeard.contains)
        case .starterDeck: !keptWords.isEmpty
        default: true
        }
    }

    public var canGoBack: Bool { !history.isEmpty && step != .handoff }

    /// Fraction for the progress bar over the steps that show it.
    public var progress: Double {
        let steps = OnboardingStep.allCases.filter(\.showsProgress)
        guard let i = steps.firstIndex(of: step) else { return step == .handoff ? 1 : 0 }
        return Double(i + 1) / Double(steps.count)
    }

    public var keptWords: [StarterWord] {
        StarterDeck.words.filter { !excludedWords.contains($0.hanzi) }
    }

    public var isFinished: Bool { step == .handoff }

    // MARK: Mutations

    /// Moves to the next step if allowed. Returns whether it moved.
    @discardableResult
    public mutating func advance() -> Bool {
        guard canAdvance, var next = OnboardingStep(rawValue: step.rawValue + 1) else { return false }
        if next == .pinyinIntro && !runsPrimer {
            next = .starterDeck
            skippedPrimer = true
        }
        history.append(step)
        step = next
        return true
    }

    @discardableResult
    public mutating func back() -> Bool {
        guard canGoBack, let prev = history.popLast() else { return false }
        step = prev
        if step < .pinyinIntro { skippedPrimer = false }
        return true
    }

    /// Whether the primer runs after the daily goal: user override, else the placement's default.
    public var runsPrimer: Bool { wantsPrimer ?? (placement?.runsPrimer ?? true) }

    /// "I already know pinyin": jump from inside the primer to the starter deck.
    public mutating func skipPrimer() {
        guard OnboardingStep.primerSteps.contains(step) else { return }
        history.append(step)
        skippedPrimer = true
        step = .starterDeck
    }

    public mutating func toggle(_ motivation: Motivation) {
        if motivations.contains(motivation) { motivations.remove(motivation) } else { motivations.insert(motivation) }
    }

    public mutating func markHeard(_ tone: Tone) { tonesHeard.insert(tone) }

    public mutating func toggleWord(_ hanzi: String) {
        if excludedWords.contains(hanzi) { excludedWords.remove(hanzi) } else { excludedWords.insert(hanzi) }
    }

    /// Puts the flow back to the start (e.g. "Replay onboarding" in Settings).
    public mutating func reset() { self = OnboardingFlow() }

    /// Final result. Valid at any point; uses the recommended goal if none was picked.
    public func result(now: Date = Date()) -> OnboardingResult {
        OnboardingResult(
            placement: placement ?? .zero,
            motivations: Motivation.allCases.filter(motivations.contains),
            dailyGoal: dailyGoal ?? .recommended,
            starterWords: keptWords,
            toneScore: toneScore,
            wordScore: wordScore,
            skippedPrimer: skippedPrimer,
            completedAt: now
        )
    }
}
