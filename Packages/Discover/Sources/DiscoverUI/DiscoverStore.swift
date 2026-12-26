#if canImport(SwiftUI)
import SwiftUI
import Observation
import DiscoverCore

/// What Discover needs from the host app. All closures run on the main actor.
public struct DiscoverActions {
    /// Speak hanzi aloud (e.g. `Speaker.shared.speak`).
    public var speak: @MainActor (String) -> Void
    /// Add a word to the flashcard deck; return false if it was already there.
    public var addWord: @MainActor (HSKWord) -> Bool
    /// Open a reel in the feed.
    public var playClip: @MainActor (String) -> Void

    public init(speak: @escaping @MainActor (String) -> Void = { _ in },
                addWord: @escaping @MainActor (HSKWord) -> Bool = { _ in false },
                playClip: @escaping @MainActor (String) -> Void = { _ in }) {
        self.speak = speak; self.addWord = addWord; self.playClip = playClip
    }
}

/// Owns the sentence bank (Documents/sentence_bank.json) and today's word of the day.
/// The host app feeds it the deck state via `update(known:learning:clips:watched:)`.
@Observable @MainActor
public final class DiscoverStore {
    public private(set) var bank: SentenceBank
    public private(set) var wordOfTheDay: HSKWord?
    public private(set) var playlist: [ComprehensionScore] = []
    public private(set) var unlockWords: [String] = []
    public private(set) var known: Set<String> = []
    public private(set) var learning: Set<String> = []

    public var ranker = ComprehensibleInputRanker()
    public var picker = WordOfTheDayPicker()
    public let strokes: StrokeLibrary

    @ObservationIgnored private let store: SentenceBankStore
    @ObservationIgnored private let words: [HSKWord]
    @ObservationIgnored private let defaults: UserDefaults
    private static let wotdKey = "discover.wotd"   // "dayNumber|hanzi": keeps today's pick after it's added

    public init(store: SentenceBankStore = .default, words: [HSKWord] = HSKWordList.bundled,
                strokes: StrokeLibrary = .shared, defaults: UserDefaults = .standard) {
        self.store = store
        self.words = words
        self.strokes = strokes
        self.defaults = defaults
        self.bank = store.load()
        refreshWordOfTheDay()
    }

    // MARK: Deck state from the host

    /// Call on launch and whenever the deck or the clip list changes.
    /// - known: hanzi of mature cards; learning: hanzi of other cards in the deck.
    public func update(known: Set<String>, learning: Set<String>, clips: [PlaylistClip], watched: Set<String> = []) {
        self.known = known
        self.learning = learning
        playlist = ranker.rank(clips, known: known, learning: learning, watched: watched)
        unlockWords = ranker.unlockWords(playlist, limit: 8)
        refreshWordOfTheDay()
    }

    public func isInDeck(_ hanzi: String) -> Bool { known.contains(hanzi) || learning.contains(hanzi) }

    // MARK: Word of the day

    public func refreshWordOfTheDay(now: Date = Date()) {
        let day = picker.dayNumber(for: now)
        if let saved = defaults.string(forKey: Self.wotdKey) {
            let parts = saved.split(separator: "|", maxSplits: 1).map(String.init)
            if parts.count == 2, Int(parts[0]) == day, let w = words.first(where: { $0.hanzi == parts[1] }) {
                wordOfTheDay = w
                return
            }
        }
        wordOfTheDay = picker.pick(for: now, from: words, known: known.union(learning))
        if let w = wordOfTheDay { defaults.set("\(day)|\(w.hanzi)", forKey: Self.wotdKey) }
    }

    // MARK: Sentence bank

    /// Call from the app wherever a word is added from a reel, with the segment it came from.
    @discardableResult
    public func saveSentence(_ sentence: MinedSentence, forWord word: String?) -> MinedSentence {
        let saved = bank.save(sentence, forWord: word)
        persist()
        return saved
    }

    public func removeSentence(id: UUID) { bank.remove(id: id); persist() }
    public func toggleFavorite(id: UUID) { bank.toggleFavorite(id: id); persist() }
    /// Call when a card is deleted.
    public func unlink(word: String) { bank.unlink(word: word); persist() }
    public func sentences(for word: String) -> [MinedSentence] { bank.sentences(for: word) }

    private func persist() { try? store.save(bank) }
}
#endif
