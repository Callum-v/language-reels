import Foundation

/// The learner's progress. Plain value type; persist via `ProgressStorage`.
public struct StudyProgress: Codable, Equatable, Sendable {
    public var learnedRanks: Set<Int>
    /// Batch indices (1-based) explicitly marked learned.
    public var completedBatches: Set<Int>
    /// Best quiz score (correct answers) per grammar lesson id.
    public var quizBestScores: [String: Int]

    public init(learnedRanks: Set<Int> = [], completedBatches: Set<Int> = [], quizBestScores: [String: Int] = [:]) {
        self.learnedRanks = learnedRanks
        self.completedBatches = completedBatches
        self.quizBestScores = quizBestScores
    }

    public mutating func markLearned(_ word: Word) { learnedRanks.insert(word.rank) }
    public mutating func markLearned(rank: Int) { learnedRanks.insert(rank) }

    /// Marks every word in the batch learned and records the batch as complete.
    public mutating func markLearned(_ batch: WordBatch) {
        learnedRanks.formUnion(batch.ranks)
        completedBatches.insert(batch.index)
    }

    public func isLearned(_ word: Word) -> Bool { learnedRanks.contains(word.rank) }

    public func isBatchComplete(_ batch: WordBatch) -> Bool {
        completedBatches.contains(batch.index) || (!batch.words.isEmpty && batch.ranks.allSatisfy(learnedRanks.contains))
    }

    /// Fraction (0...1) of the tier's words learned.
    public func progress(for tier: WordTier, in library: StudyLibrary) -> Double {
        let list = library.words(for: tier)
        guard !list.isEmpty else { return 0 }
        let learned = list.filter { learnedRanks.contains($0.rank) }.count
        return Double(learned) / Double(list.count)
    }

    /// First incomplete batch in the tier, or nil when the tier is done.
    public func nextBatch(for tier: WordTier, in library: StudyLibrary) -> WordBatch? {
        library.batches(for: tier).first { !isBatchComplete($0) }
    }

    /// Records a quiz attempt, keeping the best score. Returns true if it is a new best.
    @discardableResult
    public mutating func recordQuiz(lessonID: String, score: Int) -> Bool {
        if let best = quizBestScores[lessonID], best >= score { return false }
        quizBestScores[lessonID] = score
        return true
    }

    public func bestScore(lessonID: String) -> Int? { quizBestScores[lessonID] }
}

/// Persists `StudyProgress`.
public protocol ProgressStorage: AnyObject {
    func load() -> StudyProgress
    func save(_ progress: StudyProgress)
}

public final class InMemoryProgressStorage: ProgressStorage {
    private var stored: StudyProgress
    public init(_ initial: StudyProgress = StudyProgress()) { stored = initial }
    public func load() -> StudyProgress { stored }
    public func save(_ progress: StudyProgress) { stored = progress }
}

public final class UserDefaultsProgressStorage: ProgressStorage {
    private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults = .standard, key: String = "study.progress.v1") {
        self.defaults = defaults
        self.key = key
    }

    public func load() -> StudyProgress {
        guard let data = defaults.data(forKey: key),
              let p = try? JSONDecoder().decode(StudyProgress.self, from: data) else { return StudyProgress() }
        return p
    }

    public func save(_ progress: StudyProgress) {
        if let data = try? JSONEncoder().encode(progress) { defaults.set(data, forKey: key) }
    }
}
