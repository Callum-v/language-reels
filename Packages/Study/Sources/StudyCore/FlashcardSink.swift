import Foundation

/// Bridge into the host app's flashcard deck.
public protocol StudyFlashcardSink {
    /// Adds the word; returns false if it was already present.
    func addToFlashcards(_ word: Word) -> Bool
    func isInFlashcards(_ hanzi: String) -> Bool
}

public extension StudyFlashcardSink {
    /// Adds every word; returns the number actually added.
    @discardableResult
    func addBatch(_ words: [Word]) -> Int {
        words.reduce(0) { $0 + (addToFlashcards($1) ? 1 : 0) }
    }
}
