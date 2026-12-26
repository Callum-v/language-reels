import Foundation

/// Summary handed back to the app when a session ends (feed it to incentives/XP).
public struct PracticeResult: Codable, Hashable, Sendable {
    public var mode: PracticeMode
    public var total: Int
    public var correct: Int
    public var almost: Int
    public var bestCombo: Int
    public var xp: Int
    public var duration: TimeInterval
    /// Hanzi answered wrong (or "almost"), for a "review these" list or adding to the deck.
    public var missed: [PracticeItem]

    public var accuracy: Double { total == 0 ? 0 : (Double(correct) + 0.5 * Double(almost)) / Double(total) }
    public var isPerfect: Bool { total > 0 && correct == total }

    /// 0...3 stars: ≥60%, ≥85%, 100%.
    public var stars: Int { isPerfect ? 3 : accuracy >= 0.85 ? 2 : accuracy >= 0.6 ? 1 : 0 }
}

/// Drives a list of questions: current index, combo, scoring, XP. UI-agnostic.
public struct PracticeSession: Sendable {
    public struct Answer: Hashable, Codable, Sendable {
        public var questionID: String
        public var verdict: Verdict
        public var given: String
    }

    public static let xpCorrect = 10
    public static let xpAlmost = 4
    /// Combo bonus: +2 XP per answer once combo ≥ 3, capped at +10.
    public static func comboBonus(_ combo: Int) -> Int { combo >= 3 ? min(10, 2 * (combo - 2)) : 0 }

    public let mode: PracticeMode
    public private(set) var questions: [Question]
    public private(set) var index = 0
    public private(set) var answers: [Answer] = []
    public private(set) var combo = 0
    public private(set) var bestCombo = 0
    public private(set) var xp = 0
    public let startedAt: Date

    public init(mode: PracticeMode, questions: [Question], startedAt: Date = Date()) {
        self.mode = mode
        self.questions = questions
        self.startedAt = startedAt
    }

    public var current: Question? { index < questions.count ? questions[index] : nil }
    public var isFinished: Bool { index >= questions.count }
    /// 0...1 progress for the top bar.
    public var progress: Double { questions.isEmpty ? 1 : Double(index) / Double(questions.count) }
    public var lastAnswer: Answer? { answers.last }

    /// Grade a multiple-choice pick against the current question.
    public static func verdict(for q: Question, choice: String) -> Verdict { choice == q.answer ? .correct : .wrong }

    /// Record a verdict for the current question (does not advance). Returns XP earned for it.
    @discardableResult
    public mutating func record(_ verdict: Verdict, given: String) -> Int {
        guard let q = current, answers.count == index else { return 0 }  // one answer per question
        answers.append(Answer(questionID: q.id, verdict: verdict, given: given))
        var earned = 0
        switch verdict {
        case .correct:
            combo += 1
            earned = Self.xpCorrect + Self.comboBonus(combo)
        case .almost:
            combo = 0
            earned = Self.xpAlmost
        case .wrong:
            combo = 0
        }
        bestCombo = max(bestCombo, combo)
        xp += earned
        return earned
    }

    /// Add a question to the end (used by the adaptive tone trainer, which builds one question at a time).
    public mutating func append(_ q: Question) { questions.append(q) }

    /// Move to the next question.
    public mutating func advance() {
        if index < questions.count { index += 1 }
    }

    /// Put a missed question back at the end so it is asked again (once).
    public mutating func requeueCurrentIfMissed() {
        guard let q = current, let a = answers.last, a.questionID == q.id, a.verdict != .correct,
              !q.id.hasSuffix("#again"), !questions.contains(where: { $0.id == q.id + "#again" }) else { return }
        var again = q
        again.id = q.id + "#again"
        questions.append(again)
    }

    public func result(now: Date = Date()) -> PracticeResult {
        let byID = Dictionary(questions.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var missed: [PracticeItem] = []
        for a in answers where a.verdict != .correct {
            if let item = byID[a.questionID]?.item, !missed.contains(item) { missed.append(item) }
        }
        let perfectBonus = (!answers.isEmpty && answers.allSatisfy { $0.verdict == .correct }) ? 20 : 0
        return PracticeResult(
            mode: mode,
            total: answers.count,
            correct: answers.filter { $0.verdict == .correct }.count,
            almost: answers.filter { $0.verdict == .almost }.count,
            bestCombo: bestCombo,
            xp: xp + perfectBonus,
            duration: now.timeIntervalSince(startedAt),
            missed: missed
        )
    }
}
