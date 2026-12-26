import Foundation

/// The three "memorise these first" word tiers.
public enum WordTier: String, CaseIterable, Codable, Identifiable, Sendable {
    case first100, first500, first1000

    public var id: String { rawValue }
    /// Highest rank (inclusive) in the tier.
    public var rankLimit: Int {
        switch self {
        case .first100: return 100
        case .first500: return 500
        case .first1000: return 1000
        }
    }
    public var title: String { "First \(rankLimit)" }
}

/// A daily batch: consecutive group of words (batch 1 = ranks 1-10).
public struct WordBatch: Hashable, Identifiable, Sendable {
    /// 1-based batch number ("Day N").
    public var index: Int
    public var words: [Word]
    public var id: Int { index }
    public var ranks: [Int] { words.map(\.rank) }

    public init(index: Int, words: [Word]) {
        self.index = index
        self.words = words
    }
}

public enum StudyLibraryError: Error {
    case missingResource(String)
}

/// Immutable words + grammar content.
public struct StudyLibrary: Sendable {
    public static let batchSize = 10

    public let words: [Word]
    public let lessons: [GrammarLesson]

    public init(words: [Word], lessons: [GrammarLesson]) {
        self.words = words.sorted { $0.rank < $1.rank }
        self.lessons = lessons.sorted { $0.order < $1.order }
    }

    public init(wordsData: Data, grammarData: Data) throws {
        let decoder = JSONDecoder()
        let w = try decoder.decode(WordsFile.self, from: wordsData)
        let g = try decoder.decode(GrammarFile.self, from: grammarData)
        self.init(words: w.words, lessons: g.lessons)
    }

    /// Loads words.json and grammar.json bundled with this package.
    public static func bundled() throws -> StudyLibrary {
        guard let wURL = Bundle.module.url(forResource: "words", withExtension: "json") else {
            throw StudyLibraryError.missingResource("words.json")
        }
        guard let gURL = Bundle.module.url(forResource: "grammar", withExtension: "json") else {
            throw StudyLibraryError.missingResource("grammar.json")
        }
        return try StudyLibrary(wordsData: Data(contentsOf: wURL), grammarData: Data(contentsOf: gURL))
    }

    public func words(for tier: WordTier) -> [Word] {
        words.filter { $0.rank <= tier.rankLimit }
    }

    public func batches(for tier: WordTier, size: Int = StudyLibrary.batchSize) -> [WordBatch] {
        let list = words(for: tier)
        guard size > 0 else { return [] }
        return stride(from: 0, to: list.count, by: size).map { start in
            WordBatch(index: start / size + 1, words: Array(list[start..<min(start + size, list.count)]))
        }
    }

    public func word(rank: Int) -> Word? { words.first { $0.rank == rank } }
    public func lesson(id: String) -> GrammarLesson? { lessons.first { $0.id == id } }
}
