import XCTest
@testable import StudyCore

final class StudyCoreTests: XCTestCase {
    static func synthetic(count: Int = 25) throws -> StudyLibrary {
        let words = (1...count).map { r in
            Word(rank: r, hanzi: "字\(r)", pinyin: "zì", english: "word \(r)", pos: "noun", hsk: 1,
                 example: WordExample(hanzi: "字。", pinyin: "Zì.", english: "Word."))
        }
        let wData = try JSONEncoder().encode(WordsFile(version: 1, words: words))
        let gData = Data(#"{"version":1,"lessons":[]}"#.utf8)
        return try StudyLibrary(wordsData: wData, grammarData: gData)
    }

    func testBundledDecoding() throws {
        let lib = try StudyLibrary.bundled()
        XCTAssertEqual(lib.words.count, 1000)
        XCTAssertEqual(lib.words.first?.hanzi, "的")
        XCTAssertEqual(lib.words.map(\.rank), Array(1...1000))
        XCTAssertTrue(lib.words.allSatisfy { $0.example != nil && !$0.english.isEmpty })
        XCTAssertEqual(lib.batches(for: .first100).count, 10)
        XCTAssertEqual(lib.batches(for: .first500).count, 50)
        XCTAssertEqual(lib.batches(for: .first1000).count, 100)
        XCTAssertEqual(lib.lessons.count, 18)
        XCTAssertEqual(Set(lib.lessons.map(\.id)).count, 18)
        for lesson in lib.lessons {
            XCTAssertEqual(lesson.quiz.count, 3, lesson.id)
            XCTAssertTrue((3...5).contains(lesson.examples.count), lesson.id)
            for q in lesson.quiz { XCTAssertTrue(q.choices.indices.contains(q.answer), lesson.id) }
        }
        let lesson = try XCTUnwrap(lib.lesson(id: "word-order"))
        XCTAssertEqual(lesson.examples[0].parts.first?.role, .subject)
    }

    func testTiersAndBatching() throws {
        let lib = try Self.synthetic()
        XCTAssertEqual(lib.words(for: .first100).count, 25)
        let batches = lib.batches(for: .first100)
        XCTAssertEqual(batches.count, 3)
        XCTAssertEqual(batches.map(\.index), [1, 2, 3])
        XCTAssertEqual(batches[0].ranks, Array(1...10))
        XCTAssertEqual(batches[2].words.count, 5)

        let big = try Self.synthetic(count: 600)
        XCTAssertEqual(big.words(for: .first100).count, 100)
        XCTAssertEqual(big.words(for: .first500).count, 500)
        XCTAssertEqual(big.words(for: .first1000).count, 600)
        XCTAssertEqual(big.batches(for: .first500).count, 50)
    }

    func testProgressFractionsAndNextBatch() throws {
        let lib = try Self.synthetic()
        var p = StudyProgress()
        XCTAssertEqual(p.progress(for: .first100, in: lib), 0)
        XCTAssertEqual(p.nextBatch(for: .first100, in: lib)?.index, 1)

        let batches = lib.batches(for: .first100)
        p.markLearned(batches[0])
        XCTAssertTrue(p.isBatchComplete(batches[0]))
        XCTAssertFalse(p.isBatchComplete(batches[1]))
        XCTAssertEqual(p.progress(for: .first100, in: lib), 10.0 / 25.0, accuracy: 1e-9)
        XCTAssertEqual(p.nextBatch(for: .first100, in: lib)?.index, 2)

        // Learning every word individually also completes a batch.
        for w in batches[1].words { p.markLearned(w) }
        XCTAssertTrue(p.isBatchComplete(batches[1]))
        XCTAssertEqual(p.nextBatch(for: .first100, in: lib)?.index, 3)

        p.markLearned(batches[2])
        XCTAssertEqual(p.progress(for: .first100, in: lib), 1.0)
        XCTAssertNil(p.nextBatch(for: .first100, in: lib))
    }

    func testQuizBestScoreKeepsMax() {
        var p = StudyProgress()
        XCTAssertTrue(p.recordQuiz(lessonID: "a", score: 2))
        XCTAssertFalse(p.recordQuiz(lessonID: "a", score: 1))
        XCTAssertEqual(p.bestScore(lessonID: "a"), 2)
        XCTAssertTrue(p.recordQuiz(lessonID: "a", score: 3))
        XCTAssertEqual(p.bestScore(lessonID: "a"), 3)
        XCTAssertNil(p.bestScore(lessonID: "b"))
    }

    func testUnknownRoleDecodesAsOther() throws {
        let json = Data(#"[{"text":"把","role":"ba-marker"},{"text":"我","role":"subject"}]"#.utf8)
        let parts = try JSONDecoder().decode([SentencePart].self, from: json)
        XCTAssertEqual(parts.map(\.role), [.other, .subject])
    }

    func testUserDefaultsRoundTrip() throws {
        let suite = "StudyCoreTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let storage = UserDefaultsProgressStorage(defaults: defaults, key: "p")
        XCTAssertEqual(storage.load(), StudyProgress())
        let p = StudyProgress(learnedRanks: [1, 2, 3], completedBatches: [1], quizBestScores: ["word-order": 2])
        storage.save(p)
        XCTAssertEqual(UserDefaultsProgressStorage(defaults: defaults, key: "p").load(), p)
    }

    func testInMemoryStorageAndSinkAddBatch() throws {
        let storage = InMemoryProgressStorage()
        var p = storage.load()
        p.markLearned(rank: 7)
        storage.save(p)
        XCTAssertEqual(storage.load().learnedRanks, [7])

        final class Sink: StudyFlashcardSink {
            var deck: Set<String> = ["字1"]
            func addToFlashcards(_ word: Word) -> Bool { deck.insert(word.hanzi).inserted }
            func isInFlashcards(_ hanzi: String) -> Bool { deck.contains(hanzi) }
        }
        let sink = Sink()
        let batch = try Self.synthetic().batches(for: .first100)[0]
        XCTAssertEqual(sink.addBatch(batch.words), 9)
        XCTAssertEqual(sink.addBatch(batch.words), 0)
        XCTAssertTrue(sink.isInFlashcards("字10"))
    }

    func testPinyinSegments() throws {
        func split(_ s: String) -> [String] { Pinyin.segments(s).map(\.text) }
        func tones(_ s: String) -> [Int] { Pinyin.segments(s).compactMap(\.tone) }
        XCTAssertEqual(split("xuésheng"), ["xué", "sheng"])
        XCTAssertEqual(tones("xuésheng"), [2, 5])
        XCTAssertEqual(split("gānggāng"), ["gāng", "gāng"])
        XCTAssertEqual(split("yīnwèi"), ["yīn", "wèi"])
        XCTAssertEqual(split("piàoliang"), ["piào", "liang"])
        XCTAssertEqual(split("kěnéng"), ["kě", "néng"])
        XCTAssertEqual(split("érzi"), ["ér", "zi"])
        XCTAssertEqual(split("Zhè shì wǒ de shū."), ["Zhè", " ", "shì", " ", "wǒ", " ", "de", " ", "shū", "."])
        XCTAssertEqual(tones("Nǐ hǎo ma?"), [3, 3, 5])
        XCTAssertEqual(split("Xī'ān"), ["Xī", "'", "ān"])
        // Every bundled word's pinyin must round-trip and yield at least one syllable.
        let lib = try StudyLibrary.bundled()
        for w in lib.words {
            let segs = Pinyin.segments(w.pinyin)
            XCTAssertEqual(segs.map(\.text).joined(), w.pinyin)
            XCTAssertFalse(segs.compactMap(\.tone).isEmpty, w.pinyin)
        }
    }
}
