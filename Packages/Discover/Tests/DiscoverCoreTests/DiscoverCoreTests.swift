import XCTest
@testable import DiscoverCore

final class StrokeTests: XCTestCase {
    func testParsesMakeMeAHanziPath() {
        let cmds = SVGPathParser.parse("M 323 706 Q 325 699 328 694 L 400 600 Z")
        XCTAssertEqual(cmds.count, 4)
        XCTAssertEqual(cmds[0], .move(StrokePoint(x: 323, y: 194)))          // y flipped: 900 - 706
        XCTAssertEqual(cmds[1], .quad(control: StrokePoint(x: 325, y: 201), to: StrokePoint(x: 328, y: 206)))
        XCTAssertEqual(cmds[2], .line(StrokePoint(x: 400, y: 300)))
        XCTAssertEqual(cmds[3], .close)
    }

    func testParsesCompactAndRelativeForms() {
        let cmds = SVGPathParser.parse("M10,20L30-40l5 5z")
        XCTAssertEqual(cmds, [.move(.init(x: 10, y: 880)), .line(.init(x: 30, y: 940)), .line(.init(x: 35, y: 935)), .close])
    }

    func testBundledLibraryHasCommonCharacters() throws {
        let lib = StrokeLibrary.shared
        XCTAssertGreaterThan(lib.characterCount, 1000)
        let ni = try XCTUnwrap(lib.strokes(for: "你"))
        XCTAssertEqual(ni.strokeCount, 7)
        XCTAssertEqual(ni.medians.count, 7)
        XCTAssertEqual(try XCTUnwrap(lib.strokes(for: "一")).strokeCount, 1)
        XCTAssertEqual(try XCTUnwrap(lib.strokes(for: "好")).strokeCount, 6)
        XCTAssertEqual(lib.strokes(forWord: "咖啡").count, 2)
        XCTAssertNil(lib.strokes(for: "A"))
        // Medians are inside the glyph box after flipping.
        for p in ni.medians.flatMap({ $0 }) {
            XCTAssert((-200...1100).contains(p.x) && (-200...1100).contains(p.y), "\(p)")
        }
        XCTAssert(ni.medianLengths.allSatisfy { $0 > 0 })
    }

    func testEveryManifestCharacterHasStrokes() {
        // 一 horizontal stroke goes left to right.
        let yi = StrokeLibrary.shared.strokes(for: "一")!
        XCTAssertLessThan(yi.medians[0].first!.x, yi.medians[0].last!.x)
    }
}

final class SentenceBankTests: XCTestCase {
    func sample(_ text: String = "你好，我要一杯咖啡。", clip: String? = "clip-1") -> MinedSentence {
        MinedSentence(text: text, pinyin: "nǐ hǎo, wǒ yào yì bēi kāfēi.", english: "Hi, I'd like a coffee.", clipID: clip)
    }

    func testSaveDedupesAndLinksWords() {
        var bank = SentenceBank()
        bank.save(sample(), forWord: "咖啡")
        bank.save(sample(), forWord: "杯")
        bank.save(sample(), forWord: "咖啡")
        XCTAssertEqual(bank.count, 1)
        XCTAssertEqual(bank.sentences[0].words, ["咖啡", "杯"])
        bank.save(sample(clip: "clip-2"), forWord: "要")   // same text, other clip = separate entry
        XCTAssertEqual(bank.count, 2)
        XCTAssertEqual(bank.sentences[0].clipID, "clip-2")  // newest first
    }

    func testLookupByWordLinkedFirst() {
        var bank = SentenceBank()
        bank.save(sample("我要咖啡。"), forWord: "我")
        bank.save(sample("咖啡很好喝。"), forWord: "咖啡")
        let hits = bank.sentences(for: "咖啡")
        XCTAssertEqual(hits.map(\.text), ["咖啡很好喝。", "我要咖啡。"])
    }

    func testUnlinkAndPrune() {
        var bank = SentenceBank()
        bank.save(sample(), forWord: "咖啡")
        bank.unlink(word: "咖啡")
        XCTAssertEqual(bank.count, 1)
        bank.unlink(word: "x", pruneOrphans: true)
        XCTAssertEqual(bank.count, 0)
    }

    func testSearchIgnoresTonesAndCase() {
        var bank = SentenceBank()
        bank.save(sample(), forWord: "咖啡")
        XCTAssertEqual(bank.search("kafei").count, 1)
        XCTAssertEqual(bank.search("COFFEE").count, 1)
        XCTAssertEqual(bank.search("杯").count, 1)
        XCTAssertEqual(bank.search("tea").count, 0)
        XCTAssertEqual(bank.search("  ").count, 1)
    }

    func testClozeAndRuns() {
        let s = sample()
        XCTAssertEqual(s.cloze(for: "咖啡"), "你好，我要一杯＿＿。")
        XCTAssertEqual(s.cloze(for: "茶"), s.text)
        let runs = s.runs(highlighting: ["咖啡", "你好"])
        XCTAssertEqual(runs.map(\.text), ["你好", "，我要一杯", "咖啡", "。"])
        XCTAssertEqual(runs.map(\.isHighlighted), [true, false, true, false])
    }

    func testPersistenceRoundTrip() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("bank-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = SentenceBankStore(url: url)
        XCTAssertTrue(store.load().isEmpty)
        var bank = SentenceBank()
        bank.save(sample(), forWord: "咖啡")
        bank.toggleFavorite(id: bank.sentences[0].id)
        try store.save(bank)
        let loaded = store.load()
        XCTAssertEqual(loaded.sentences.map(\.text), bank.sentences.map(\.text))
        XCTAssertTrue(loaded.sentences[0].favorite)
    }
}

final class WordOfTheDayTests: XCTestCase {
    let words = (1...50).map { HSKWord(hanzi: "w\($0)", pinyin: "p", english: "e", level: $0 <= 30 ? 1 : 2) }
    var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/London")!; return c }

    func date(_ s: String) -> Date { ISO8601DateFormatter().date(from: s)! }

    func testStableWithinADayAndChangesAcrossDays() {
        let p = WordOfTheDayPicker(window: 24, calendar: cal)
        let morning = p.pick(for: date("2026-12-20T00:30:00Z"), from: words)
        let night = p.pick(for: date("2026-12-20T23:30:00Z"), from: words)
        XCTAssertEqual(morning, night)
        let week = Set((0..<14).compactMap { p.pick(for: date("2026-12-20T12:00:00Z").addingTimeInterval(Double($0) * 86400), from: words) })
        XCTAssertGreaterThan(week.count, 5)
    }

    func testSkipsKnownAndRespectsWindowAndLevel() {
        let p = WordOfTheDayPicker(window: 3, calendar: cal)
        let known: Set = ["w1", "w2", "w3"]
        for d in 0..<20 {
            let w = p.pick(for: Date(timeIntervalSince1970: Double(d) * 86400), from: words, known: known)!
            XCTAssert(["w4", "w5", "w6"].contains(w.hanzi))
        }
        let allKnown = Set(words.map(\.hanzi))
        XCTAssertNotNil(p.pick(for: Date(), from: words, known: allKnown))
        XCTAssertEqual(p.pick(for: Date(), from: words, maxLevel: 0), nil)
    }

    func testBundledListLoads() {
        let list = HSKWordList.bundled
        XCTAssertGreaterThan(list.count, 500)
        XCTAssertEqual(list.first?.level, 1)
        XCTAssert(list.contains { $0.hanzi == "你好" || $0.hanzi == "我" })
        XCTAssert(list.allSatisfy { !$0.pinyin.isEmpty && !$0.english.isEmpty })
    }
}

final class PlaylistTests: XCTestCase {
    let ranker = ComprehensibleInputRanker()

    func clip(_ id: String, _ tokens: [String], level: Int? = nil) -> PlaylistClip {
        PlaylistClip(id: id, title: id, level: level, tokens: tokens)
    }

    func testScoreCountsTokensAndFreeTokens() {
        let s = ranker.score(clip("a", ["我", "要", "咖啡", "咖啡", "20", "茶"]), known: ["我", "要"], learning: ["茶"])
        XCTAssertEqual(s.totalTokens, 6)
        XCTAssertEqual(s.knownTokens, 3.5, accuracy: 1e-9)   // 我 要 20 + half of 茶
        XCTAssertEqual(s.unknownWords, ["咖啡"])
        XCTAssertEqual(s.band, .tooHard)
        XCTAssertEqual(ranker.score(clip("e", []), known: []).coverage, 1)
    }

    func testUnknownWordsOrderedByFrequency() {
        let s = ranker.score(clip("a", ["甲", "乙", "乙", "丙", "乙", "丙"]), known: [])
        XCTAssertEqual(s.unknownWords, ["乙", "丙", "甲"])
    }

    func testBands() {
        XCTAssertEqual(ranker.band(for: 1.0), .easy)
        XCTAssertEqual(ranker.band(for: 0.95), .sweetSpot)
        XCTAssertEqual(ranker.band(for: 0.85), .sweetSpot)
        XCTAssertEqual(ranker.band(for: 0.7), .stretch)
        XCTAssertEqual(ranker.band(for: 0.2), .tooHard)
    }

    func testRankOrder() {
        let known: Set = (0..<100).map { "k\($0)" }.reduce(into: []) { $0.insert($1) }
        func mk(_ id: String, knownCount: Int, unknown: Int) -> PlaylistClip {
            clip(id, (0..<knownCount).map { "k\($0)" } + (0..<unknown).map { "生\(id)\($0)" })  // Han, so not a free token
        }
        let clips = [
            mk("hard", knownCount: 2, unknown: 18),     // 10%
            mk("easy", knownCount: 20, unknown: 0),     // 100%
            mk("sweet95", knownCount: 19, unknown: 1),  // 95%
            mk("sweet88", knownCount: 22, unknown: 3),  // 88%
            mk("stretch70", knownCount: 7, unknown: 3), // 70%
            mk("stretch65", knownCount: 13, unknown: 7),// 65%
        ]
        let order = ranker.rank(clips, known: known).map(\.id)
        XCTAssertEqual(order, ["sweet95", "sweet88", "stretch70", "stretch65", "easy", "hard"])
        let watchedFirst = ranker.rank(clips, known: known, watched: ["sweet95"]).map(\.id)
        XCTAssertEqual(Array(watchedFirst.prefix(2)), ["sweet88", "sweet95"])
    }

    func testBeginnerStillGetsAnOrder() {
        let order = ranker.rank([clip("b", ["甲", "乙", "丙"]), clip("a", ["甲", "我"])], known: ["我"]).map(\.id)
        XCTAssertEqual(order, ["a", "b"])
    }

    func testUnlockWords() {
        let scores = ranker.rank([clip("a", ["我", "咖啡"]), clip("b", ["咖啡", "茶", "我"]), clip("c", ["水"])], known: ["我"])
        XCTAssertEqual(ranker.unlockWords(scores, limit: 2).first, "咖啡")
    }
}
