import Foundation

/// A full subtitle sentence saved from a reel, linked to the words the learner added from it.
public struct MinedSentence: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var text: String              // hanzi with punctuation, as in the manifest segment
    public var pinyin: String?
    public var english: String
    public var clipID: String?
    public var clipTitle: String?
    public var start: Double?            // seconds in the clip, to replay the line
    public var end: Double?
    /// Hanzi of the flashcards that cite this sentence, in the order they were added.
    public var words: [String]
    public var savedAt: Date
    public var favorite: Bool

    public init(id: UUID = UUID(), text: String, pinyin: String? = nil, english: String,
                clipID: String? = nil, clipTitle: String? = nil, start: Double? = nil, end: Double? = nil,
                words: [String] = [], savedAt: Date = Date(), favorite: Bool = false) {
        self.id = id; self.text = text; self.pinyin = pinyin; self.english = english
        self.clipID = clipID; self.clipTitle = clipTitle; self.start = start; self.end = end
        self.words = words; self.savedAt = savedAt; self.favorite = favorite
    }

    /// Sentence with `word` blanked out, for cloze review: "我要一杯＿＿。"
    public func cloze(for word: String, blank: String = "＿＿") -> String {
        guard !word.isEmpty, text.contains(word) else { return text }
        return text.replacingOccurrences(of: word, with: blank)
    }

    /// Splits `text` into runs, marking the runs that are one of `highlight` (longest match first).
    public func runs(highlighting highlight: [String]) -> [(text: String, isHighlighted: Bool)] {
        let targets = highlight.filter { !$0.isEmpty }.sorted { $0.count > $1.count }
        guard !targets.isEmpty else { return [(text, false)] }
        var result: [(String, Bool)] = []
        var plain = ""
        var rest = Substring(text)
        outer: while !rest.isEmpty {
            for t in targets where rest.hasPrefix(t) {
                if !plain.isEmpty { result.append((plain, false)); plain = "" }
                result.append((t, true))
                rest = rest.dropFirst(t.count)
                continue outer
            }
            plain.append(rest.removeFirst())
        }
        if !plain.isEmpty { result.append((plain, false)) }
        return result
    }
}

/// The learner's sentence bank. A value type: mutate, then persist with `SentenceBankStore`.
/// The same sentence (same text + clip) is stored once; adding another word from it links that word too.
public struct SentenceBank: Codable, Hashable, Sendable {
    public private(set) var sentences: [MinedSentence]   // newest first

    public init(sentences: [MinedSentence] = []) { self.sentences = sentences }

    public var count: Int { sentences.count }
    public var isEmpty: Bool { sentences.isEmpty }

    /// Saves `sentence` (or finds the stored copy) and links `word` to it. Returns the stored sentence.
    @discardableResult
    public mutating func save(_ sentence: MinedSentence, forWord word: String? = nil) -> MinedSentence {
        let key = Self.key(sentence.text, sentence.clipID)
        if let idx = sentences.firstIndex(where: { Self.key($0.text, $0.clipID) == key }) {
            if let word, !word.isEmpty, !sentences[idx].words.contains(word) { sentences[idx].words.append(word) }
            return sentences[idx]
        }
        var s = sentence
        if let word, !word.isEmpty, !s.words.contains(word) { s.words.append(word) }
        sentences.insert(s, at: 0)
        return s
    }

    /// Every saved sentence that contains `word` (linked or merely appearing in the text), linked ones first.
    public func sentences(for word: String) -> [MinedSentence] {
        let linked = sentences.filter { $0.words.contains(word) }
        let mentioned = sentences.filter { !$0.words.contains(word) && $0.text.contains(word) }
        return linked + mentioned
    }

    public func sentence(id: UUID) -> MinedSentence? { sentences.first { $0.id == id } }

    public mutating func remove(id: UUID) { sentences.removeAll { $0.id == id } }

    /// Unlinks `word` everywhere (e.g. its card was deleted). Sentences left with no words are kept;
    /// pass `pruneOrphans` to drop them.
    public mutating func unlink(word: String, pruneOrphans: Bool = false) {
        for i in sentences.indices { sentences[i].words.removeAll { $0 == word } }
        if pruneOrphans { sentences.removeAll { $0.words.isEmpty } }
    }

    public mutating func toggleFavorite(id: UUID) {
        if let i = sentences.firstIndex(where: { $0.id == id }) { sentences[i].favorite.toggle() }
    }

    /// Case-insensitive search over hanzi, pinyin (tone marks ignored), English and clip title.
    public func search(_ query: String) -> [MinedSentence] {
        let q = Self.fold(query.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !q.isEmpty else { return sentences }
        return sentences.filter { s in
            [s.text, s.pinyin ?? "", s.english, s.clipTitle ?? "", s.words.joined(separator: " ")]
                .contains { Self.fold($0).contains(q) }
        }
    }

    static func key(_ text: String, _ clip: String?) -> String {
        let core = text.filter { !$0.isWhitespace }
        return "\(clip ?? "")|\(core)"
    }

    static func fold(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
    }
}

/// JSON persistence for `SentenceBank` (default: Documents/sentence_bank.json).
public struct SentenceBankStore: Sendable {
    public let url: URL

    public init(url: URL) { self.url = url }

    public static var `default`: SentenceBankStore {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return SentenceBankStore(url: dir.appendingPathComponent("sentence_bank.json"))
    }

    public func load() -> SentenceBank {
        guard let data = try? Data(contentsOf: url) else { return SentenceBank() }
        let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
        return (try? dec.decode(SentenceBank.self, from: data)) ?? SentenceBank()
    }

    public func save(_ bank: SentenceBank) throws {
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601; enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try enc.encode(bank).write(to: url, options: .atomic)
    }
}
