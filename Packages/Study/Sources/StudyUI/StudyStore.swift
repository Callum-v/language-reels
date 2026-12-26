#if canImport(SwiftUI)
import SwiftUI
import StudyCore

/// Observable wrapper around library + progress + storage + flashcard sink.
/// Main-actor isolated: create and use it from SwiftUI views / main-actor code.
@MainActor
public final class StudyStore: ObservableObject {
    public let library: StudyLibrary
    public let sink: (any StudyFlashcardSink)?
    private let storage: any ProgressStorage
    /// Non-nil when the library could not be loaded (shown as an error state).
    public let loadError: String?
    @Published public private(set) var progress: StudyProgress
    /// Bumped whenever the flashcard deck may have changed, to refresh "+" / "Added" buttons.
    @Published public private(set) var flashcardRevision = 0

    public init(library: StudyLibrary,
                sink: (any StudyFlashcardSink)? = nil,
                storage: any ProgressStorage = UserDefaultsProgressStorage(),
                loadError: String? = nil) {
        self.library = library
        self.sink = sink
        self.storage = storage
        self.loadError = loadError
        self.progress = storage.load()
    }

    /// Loads the bundled library; on failure the store is empty and `loadError` is set.
    public convenience init(bundledWithSink sink: (any StudyFlashcardSink)? = nil,
                            storage: any ProgressStorage = UserDefaultsProgressStorage()) {
        let library: StudyLibrary
        let loadError: String?
        do {
            library = try StudyLibrary.bundled()
            loadError = nil
        } catch {
            library = StudyLibrary(words: [], lessons: [])
            loadError = String(describing: error)
        }
        self.init(library: library, sink: sink, storage: storage, loadError: loadError)
    }

    private func mutate(_ change: (inout StudyProgress) -> Void) {
        var p = progress
        change(&p)
        progress = p
        storage.save(p)
    }

    // MARK: Words
    public func batches(for tier: WordTier) -> [WordBatch] { library.batches(for: tier) }
    public func fraction(for tier: WordTier) -> Double { progress.progress(for: tier, in: library) }
    public func learnedCount(for tier: WordTier) -> Int {
        library.words(for: tier).filter { progress.learnedRanks.contains($0.rank) }.count
    }
    public func nextBatch(for tier: WordTier) -> WordBatch? { progress.nextBatch(for: tier, in: library) }
    public func isComplete(_ batch: WordBatch) -> Bool { progress.isBatchComplete(batch) }
    public func learnedCount(in batch: WordBatch) -> Int { batch.words.filter { progress.isLearned($0) }.count }
    public func isLearned(_ word: Word) -> Bool { progress.isLearned(word) }
    public func markLearned(_ batch: WordBatch) { mutate { $0.markLearned(batch) } }
    public func markLearned(_ word: Word) { mutate { $0.markLearned(word) } }

    // MARK: Flashcards
    public var hasFlashcards: Bool { sink != nil }

    public func isInFlashcards(_ word: Word) -> Bool {
        sink?.isInFlashcards(word.hanzi) ?? false
    }

    @discardableResult
    public func addToFlashcards(_ word: Word) -> Bool {
        guard let sink else { return false }
        let added = sink.addToFlashcards(word)
        flashcardRevision += 1
        return added
    }

    @discardableResult
    public func addAllToFlashcards(_ words: [Word]) -> Int {
        guard let sink else { return 0 }
        let n = sink.addBatch(words)
        flashcardRevision += 1
        return n
    }

    /// Call when the deck may have changed elsewhere (views call it on appear).
    public func refreshFlashcards() { flashcardRevision += 1 }

    // MARK: Grammar
    public func bestScore(_ lesson: GrammarLesson) -> Int? { progress.bestScore(lessonID: lesson.id) }

    @discardableResult
    public func recordQuiz(_ lesson: GrammarLesson, score: Int) -> Bool {
        var isBest = false
        mutate { isBest = $0.recordQuiz(lessonID: lesson.id, score: score) }
        return isBest
    }
}
#endif
