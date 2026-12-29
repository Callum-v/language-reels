import Foundation
import SQLite3

/// One CC-CEDICT entry from the bundled `cedict.sqlite` (built by tools/dictionary/build_dict.py).
struct DictEntry: Hashable, Identifiable, Sendable {
    var id: Int
    var simplified: String
    var traditional: String
    /// Tone marks, space between syllables: "nǐ hǎo".
    var pinyin: String
    /// CC-CEDICT numbered pinyin: "ni3 hao3".
    var pinyinNumbered: String
    /// Every sense, in CC-CEDICT order.
    var senses: [String]
    /// Short gloss (~40 chars, "; " between senses). Same text the clip pipeline writes to manifest.json.
    var gloss: String
    /// HSK 3.x level 1-6, 7 = advanced band (HSK 7-9). Nil if not on the list.
    var hsk: Int?
    /// SUBTLEX-CH frequency rank, 1 = most common word in film/TV subtitles. Nil if unseen.
    var frequencyRank: Int?
    /// Occurrences per million words in SUBTLEX-CH.
    var perMillion: Double?
    /// The best reading for this word when it has several.
    var isPrimary: Bool

    /// Tone numbers (1-4, 5 = neutral) per syllable, for tone colouring.
    var tones: [Int] {
        pinyinNumbered.split(separator: " ").map { s in s.last?.wholeNumberValue ?? 5 }
    }
}

/// Offline Chinese-English dictionary. Read-only, safe to call from any thread.
///
///     let e = ChineseDictionary.shared?.best("咖啡")   // kā fēi · coffee (loanword) · HSK 2
///
final class ChineseDictionary: @unchecked Sendable {
    static let shared: ChineseDictionary? = {
        guard let url = Bundle.main.url(forResource: "cedict", withExtension: "sqlite") else {
            assertionFailure("cedict.sqlite missing from app bundle")
            return nil
        }
        return try? ChineseDictionary(url: url)
    }()

    struct OpenError: Error { var message: String }

    private var db: OpaquePointer?
    private let lock = NSLock()
    private var cache: [String: [DictEntry]] = [:]
    /// By their SQL. Preparing one takes as long as the lookup itself.
    private var statements: [String: OpaquePointer] = [:]
    /// Longest simplified/traditional headword, for segmentation.
    private(set) var maxWordLength = 8

    init(url: URL) throws {
        // immutable=1: bundle file never changes, so SQLite skips locking.
        let uri = "file:\(url.path(percentEncoded: true))?immutable=1"
        let flags = SQLITE_OPEN_READONLY | SQLITE_OPEN_URI | SQLITE_OPEN_NOMUTEX
        guard sqlite3_open_v2(uri, &db, flags, nil) == SQLITE_OK else {
            let msg = db.map { String(cString: sqlite3_errmsg($0)) } ?? "open failed"
            sqlite3_close(db)
            db = nil
            throw OpenError(message: msg)
        }
        if let v = meta("max_word_length").flatMap(Int.init) { maxWordLength = v }
    }

    deinit {
        statements.values.forEach { sqlite3_finalize($0) }
        if db != nil { sqlite3_close(db) }
    }

    // MARK: Lookup

    /// All entries for a word (simplified or traditional), primary reading first, then by frequency.
    func lookup(_ word: String) -> [DictEntry] {
        let w = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !w.isEmpty else { return [] }
        lock.lock(); defer { lock.unlock() }
        if let hit = cache[w] { return hit }
        var rows = query("""
            SELECT \(Self.columns) FROM entries WHERE simplified = ?1
            ORDER BY is_primary DESC, id
            """, [w])
        if rows.isEmpty {
            rows = query("""
                SELECT \(Self.columns) FROM entries WHERE traditional = ?1
                ORDER BY is_primary DESC, id
                """, [w])
        }
        if let word = rows.first?.simplified, let usual = EverydayMeanings.usual[word] { rows = Self.put(usual, first: rows) }
        if cache.count > 2000 { cache.removeAll(keepingCapacity: true) }
        cache[w] = rows
        return rows
    }

    /// The single best entry for a word, or nil if it isn't in the dictionary.
    func best(_ word: String) -> DictEntry? { lookup(word).first }

    /// The best entry for each word of a split line. The word before decides between "only" and "three cats" for 只.
    func best(inLine words: [String]) -> [DictEntry?] {
        words.indices.map { i in
            let rows = lookup(words[i])
            guard i > 0, let before = words[i - 1].last, let word = rows.first?.simplified else { return rows.first }
            let number = before.isNumber || "几两幾兩".contains(before)
            let counted = (number ? EverydayMeanings.onTheClock[word] : nil)
                ?? (number || "每这那哪這".contains(before) ? EverydayMeanings.counted[word] : nil)
            return counted.map { Self.put($0, first: rows) }?.first ?? rows.first
        }
    }

    /// Moves the entry with this reading to the front and gives it this meaning. The one it replaces goes last.
    private static func put(_ usual: (reading: String, meaning: String), first rows: [DictEntry]) -> [DictEntry] {
        let same = rows.indices.filter { rows[$0].pinyinNumbered == usual.reading }
        // 年 has a second, rarer entry with the same reading, 秊 "grain", so a plain "year" wins there.
        guard let i = same.first(where: { rows[$0].senses.contains(usual.meaning) }) ?? same.first else { return rows }
        var entry = rows[i]
        entry.gloss = usual.meaning
        var rest = rows
        rest.remove(at: i)
        if i > 0 { rest.append(rest.removeFirst()) }
        return [entry] + rest
    }

    /// Entry for a word, or a best-effort one built from its parts (e.g. 打篮球 = 打 + 篮球)
    /// when the whole word isn't in CC-CEDICT. Nil only if no part is found.
    func bestOrComposed(_ word: String) -> DictEntry? {
        if let e = best(word) { return e }
        let parts = segment(word).compactMap { best($0) }
        guard !parts.isEmpty else { return nil }
        return DictEntry(
            id: -1, simplified: word, traditional: parts.map(\.traditional).joined(),
            pinyin: parts.map(\.pinyin).joined(separator: " "),
            pinyinNumbered: parts.map(\.pinyinNumbered).joined(separator: " "),
            senses: [parts.map { "\($0.simplified): \($0.gloss)" }.joined(separator: " + ")],
            gloss: parts.map { $0.gloss.components(separatedBy: "; ").first ?? $0.gloss }.joined(separator: " + "),
            hsk: nil, frequencyRank: nil, perMillion: nil, isPrimary: true)
    }

    /// Search by pinyin, with or without tones/spaces: "nihao", "ni hao", "nǐ hǎo", "lv4" all work.
    /// Returns primary entries, most frequent first.
    func search(pinyin: String, limit: Int = 30) -> [DictEntry] {
        let key = Self.plainPinyin(pinyin)
        guard !key.isEmpty else { return [] }
        lock.lock(); defer { lock.unlock() }
        return query("""
            SELECT \(Self.columns) FROM entries WHERE pinyin_plain = ?1 AND is_primary = 1
            ORDER BY freq_rank IS NULL, freq_rank, hsk IS NULL, hsk LIMIT \(limit)
            """, [key])
    }

    /// Search English senses (substring match, slow-ish: a full scan of ~120k rows, ~50 ms).
    func search(english: String, limit: Int = 30) -> [DictEntry] {
        let q = english.trimmingCharacters(in: .whitespaces)
        guard q.count >= 2 else { return [] }
        lock.lock(); defer { lock.unlock() }
        return query("""
            SELECT \(Self.columns) FROM entries
            WHERE is_primary = 1 AND (gloss LIKE '%' || ?1 || '%')
            ORDER BY freq_rank IS NULL, freq_rank LIMIT \(limit)
            """, [q])
    }

    // MARK: Segmentation

    /// Splits hanzi into the fewest dictionary words; on a tie, the split with the more common words wins
    /// (有机会 = 有 + 机会). A character that isn't in the dictionary is its own word. Non-hanzi runs (punctuation,
    /// Latin, digits) come back as their own tokens. A fallback for text the pipeline didn't tokenise.
    func segment(_ text: String) -> [String] {
        let chars = Array(text)
        var out: [String] = []
        var i = 0
        while i < chars.count {
            let han = chars[i].isHan
            var end = i
            while end < chars.count, chars[end].isHan == han { end += 1 }
            guard han else {
                let run = String(chars[i..<end]).trimmingCharacters(in: .whitespaces)
                if !run.isEmpty { out.append(run) }
                i = end; continue
            }
            // splits[k]: the best split of the run from its k-th character on, worked out from the end backwards.
            let n = end - i
            var splits = [(words: Int, score: Double, first: Int)](repeating: (0, 0, 0), count: n + 1)
            for k in stride(from: n - 1, through: 0, by: -1) {
                splits[k].words = .max
                for len in 1...max(1, min(maxWordLength, n - k)) {
                    let word = String(chars[i + k..<i + k + len])
                    // 都会 "metropolis" is rare; in speech it is 都 + 会, "all can".
                    let entry = word == "都会" || word == "都會" ? nil : best(word)
                    guard entry != nil || len == 1 else { continue }
                    let rest = splits[k + len]
                    let words = rest.words + 1
                    let score = rest.score + log(max(entry?.perMillion ?? 0, 0.01))
                    if words < splits[k].words || (words == splits[k].words && score > splits[k].score) {
                        splits[k] = (words, score, len)
                    }
                }
            }
            while i < end {
                let len = splits[n - (end - i)].first
                out.append(String(chars[i..<i + len]))
                i += len
            }
        }
        return out
    }

    // MARK: Helpers

    /// "Nǐ Hǎo" / "ni3 hao3" / "lü" -> "nihao" / "nihao" / "lv". Matches the DB's pinyin_plain.
    static func plainPinyin(_ s: String) -> String {
        let lowered = s.lowercased().replacingOccurrences(of: "u:", with: "v")
            .replacingOccurrences(of: "ü", with: "v").replacingOccurrences(of: "ǖ", with: "v")
            .replacingOccurrences(of: "ǘ", with: "v").replacingOccurrences(of: "ǚ", with: "v")
            .replacingOccurrences(of: "ǜ", with: "v")
        let folded = lowered.folding(options: .diacriticInsensitive, locale: nil)
        return String(folded.unicodeScalars.filter { $0.value >= 97 && $0.value <= 122 }.map(Character.init))
    }

    func meta(_ key: String) -> String? {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, "SELECT value FROM meta WHERE key = ?1", -1, &stmt, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_text(stmt, 1, key, -1, Self.transient)
        guard sqlite3_step(stmt) == SQLITE_ROW, let c = sqlite3_column_text(stmt, 0) else { return nil }
        return String(cString: c)
    }

    private static let columns = "id, simplified, traditional, pinyin, pinyin_num, english, gloss, hsk, freq_rank, freq_pm, is_primary"
    private static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    /// Caller holds `lock`.
    private func query(_ sql: String, _ args: [String]) -> [DictEntry] {
        var stmt = statements[sql]
        if stmt == nil {
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
            statements[sql] = stmt
        }
        defer { sqlite3_reset(stmt) }
        for (i, a) in args.enumerated() { sqlite3_bind_text(stmt, Int32(i + 1), a, -1, Self.transient) }
        var rows: [DictEntry] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            func text(_ i: Int32) -> String { sqlite3_column_text(stmt, i).map { String(cString: $0) } ?? "" }
            func int(_ i: Int32) -> Int? { sqlite3_column_type(stmt, i) == SQLITE_NULL ? nil : Int(sqlite3_column_int64(stmt, i)) }
            func dbl(_ i: Int32) -> Double? { sqlite3_column_type(stmt, i) == SQLITE_NULL ? nil : sqlite3_column_double(stmt, i) }
            rows.append(DictEntry(
                id: int(0) ?? 0, simplified: text(1), traditional: text(2), pinyin: text(3),
                pinyinNumbered: text(4), senses: text(5).components(separatedBy: "/"), gloss: text(6),
                hsk: int(7), frequencyRank: int(8), perMillion: dbl(9), isPrimary: int(10) == 1))
        }
        return rows
    }
}

extension Character {
    /// CJK ideograph (incl. extension A and compatibility ideographs).
    var isHan: Bool {
        unicodeScalars.allSatisfy { s in
            (0x4E00...0x9FFF).contains(s.value) || (0x3400...0x4DBF).contains(s.value)
                || (0x20000...0x2EBEF).contains(s.value) || (0xF900...0xFAFF).contains(s.value) || s.value == 0x3007
        }
    }
}

extension Word {
    /// Dictionary entry for a word: the one with the reading shown (只 zhī or zhǐ), else the best, else a composed one.
    var dictEntry: DictEntry? {
        guard let dictionary = ChineseDictionary.shared else { return nil }
        return dictionary.lookup(hanzi).first { $0.pinyin == pinyin } ?? dictionary.bestOrComposed(hanzi)
    }
}
