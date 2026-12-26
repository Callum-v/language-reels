import XCTest
@testable import PracticeCore

final class PinyinTests: XCTestCase {
    func testParseMarkedAndNumbered() {
        XCTAssertEqual(Pinyin.parse("nǐ"), Syllable(base: "ni", tone: .third))
        XCTAssertEqual(Pinyin.parse("ni3"), Syllable(base: "ni", tone: .third))
        XCTAssertEqual(Pinyin.parse("lv4"), Syllable(base: "lü", tone: .fourth))
        XCTAssertEqual(Pinyin.parse("lǜ"), Syllable(base: "lü", tone: .fourth))
        XCTAssertEqual(Pinyin.parse("ma"), Syllable(base: "ma", tone: .neutral))
        XCTAssertEqual(Pinyin.parse("ma5").tone, .neutral)
    }

    func testSplitRuns() {
        XCTAssertEqual(Pinyin.syllables("nǐhǎo").map(\.marked), ["nǐ", "hǎo"])
        XCTAssertEqual(Pinyin.syllables("ni3hao3").map(\.numbered), ["ni3", "hao3"])
        XCTAssertEqual(Pinyin.syllables("Zhōngguó").map(\.base), ["zhong", "guo"])
        XCTAssertEqual(Pinyin.syllables("nǐ hǎo ma?").count, 3)
        XCTAssertEqual(Pinyin.syllables("xian").count, 1)
    }

    func testMarkPlacement() {
        XCTAssertEqual(Pinyin.numberedToMarked("hao3"), "hǎo")
        XCTAssertEqual(Pinyin.numberedToMarked("gou3"), "gǒu")
        XCTAssertEqual(Pinyin.numberedToMarked("gui4"), "guì")
        XCTAssertEqual(Pinyin.numberedToMarked("liu2"), "liú")
        XCTAssertEqual(Pinyin.numberedToMarked("nv3"), "nǚ")
        XCTAssertEqual(Pinyin.numberedToMarked("xue2 sheng5"), "xué sheng")
        XCTAssertEqual(Pinyin.markedToNumbered("kā fēi"), "ka1 fei1")
    }

    func testToneInfo() {
        XCTAssertTrue(Pinyin.containsToneInfo("ni3"))
        XCTAssertTrue(Pinyin.containsToneInfo("nǐ"))
        XCTAssertFalse(Pinyin.containsToneInfo("ni hao"))
    }

    func testInventoryCoversToneBank() {
        for s in ToneBank.samples { XCTAssertTrue(SyllableInventory.all.contains(s.base), s.base) }
        XCTAssertGreaterThan(ToneBank.samples.count, 200)
    }
}

final class ToneTrainerTests: XCTestCase {
    func testQuestionShape() {
        var t = ToneTrainer(seed: 1)
        let q = t.next()
        XCTAssertEqual(q.kind, .tone)
        XCTAssertEqual(q.choices.map(\.id), ["1", "2", "3", "4"])
        XCTAssertNotNil(q.audio)
        XCTAssertTrue(["1", "2", "3", "4"].contains(q.answer))
    }

    func testMissServesContrastPair() {
        var t = ToneTrainer(seed: 2)
        // Find a question whose syllable has a sample in another tone.
        var q = t.next()
        var wrong = ""
        for _ in 0..<50 {
            let others = t.samples.filter { $0.base == q.prompt && String($0.tone.rawValue) != q.answer }
            if let o = others.first { wrong = String(o.tone.rawValue); break }
            q = t.next()
        }
        XCTAssertFalse(wrong.isEmpty)
        XCTAssertEqual(t.answer(q, picked: wrong), .wrong)
        let next = t.next()
        XCTAssertEqual(next.prompt, q.prompt)
        XCTAssertEqual(next.answer, wrong)
    }

    func testStatsAndWeights() {
        var s = ToneStats()
        for _ in 0..<4 { s.record(asked: .second, picked: .third) }
        for _ in 0..<4 { s.record(asked: .first, picked: .first) }
        XCTAssertEqual(s.accuracy(.first), 1)
        XCTAssertEqual(s.accuracy(.second), 0)
        XCTAssertGreaterThan(s.weight(.second), s.weight(.first))
        XCTAssertEqual(s.worstPair?.0, .second)
        XCTAssertEqual(s.worstPair?.1, .third)
        XCTAssertEqual(s.overallAccuracy, 0.5)
    }
}

final class QuizTests: XCTestCase {
    let deck = [
        PracticeItem(hanzi: "苹果", pinyin: "píng guǒ", english: "apple"),
        PracticeItem(hanzi: "书", pinyin: "shū", english: "book"),
        PracticeItem(hanzi: "好", pinyin: "hǎo", english: "good; well"),
    ]

    func testListeningUsesPaddingAndHasOneAnswer() {
        let quiz = ListeningQuiz(items: deck)
        XCTAssertTrue(quiz.isPlayable)
        let qs = quiz.questions(count: 10, seed: 7)
        XCTAssertEqual(qs.count, 3)
        for q in qs {
            XCTAssertEqual(q.choices.count, 4)
            XCTAssertEqual(q.choices.filter { $0.id == q.answer }.count, 1)
            XCTAssertEqual(Set(q.choices.map(\.label)).count, 4)
            XCTAssertEqual(q.audio, q.answer)
        }
        XCTAssertEqual(qs.first { $0.answer == "好" }?.choices.first { $0.id == "好" }?.label, "good")
    }

    func testListeningDeterministic() {
        let quiz = ListeningQuiz(items: deck)
        XCTAssertEqual(quiz.questions(seed: 3), quiz.questions(seed: 3))
    }

    func testPriorityFirst() {
        let qs = ListeningQuiz(items: deck).questions(count: 1, priority: ["书"], seed: 9)
        XCTAssertEqual(qs.first?.answer, "书")
    }

    func testTypingGrades() {
        XCTAssertEqual(PinyinDrill.grade("ping2 guo3", expected: "píng guǒ").verdict, .correct)
        XCTAssertEqual(PinyinDrill.grade("ping2guo3", expected: "píng guǒ").verdict, .correct)
        XCTAssertEqual(PinyinDrill.grade("píng guǒ", expected: "píng guǒ").verdict, .correct)
        XCTAssertEqual(PinyinDrill.grade("PING2 GUO3", expected: "píng guǒ").verdict, .correct)
        let r = PinyinDrill.grade("ping1 guo3", expected: "píng guǒ")
        XCTAssertEqual(r.verdict, .almost)
        XCTAssertEqual(r.marks.map(\.status), [.wrongTone, .correct])
        XCTAssertEqual(PinyinDrill.grade("bing2 guo3", expected: "píng guǒ").verdict, .wrong)
        XCTAssertEqual(PinyinDrill.grade("ping2", expected: "píng guǒ").marks.last?.status, .missing)
        XCTAssertEqual(PinyinDrill.grade("ping guo", expected: "píng guǒ").verdict, .almost)
        XCTAssertEqual(PinyinDrill.grade("ping guo", expected: "píng guǒ", requireTones: false).verdict, .correct)
    }

    func testTypingNeutralTone() {
        XCTAssertEqual(PinyinDrill.grade("xie4 xie", expected: "xiè xie").verdict, .correct)
        XCTAssertEqual(PinyinDrill.grade("xie4 xie5", expected: "xiè xie").verdict, .correct)
        XCTAssertEqual(PinyinDrill.grade("xie4 xie0", expected: "xiè xie").verdict, .correct)
        XCTAssertEqual(PinyinDrill.grade("nv3 er2", expected: "nǚ ér").verdict, .correct)
    }

    func testClipQuizMixesKinds() {
        let words = [
            ClipWord(hanzi: "我", pinyin: "wǒ", english: "I; me", sentence: "我喜欢咖啡。", sentenceEnglish: "I like coffee."),
            ClipWord(hanzi: "喜欢", pinyin: "xǐ huan", english: "to like", sentence: "我喜欢咖啡。", sentenceEnglish: "I like coffee.", hsk: 1),
            ClipWord(hanzi: "咖啡", pinyin: "kā fēi", english: "coffee", sentence: "我喜欢咖啡。", sentenceEnglish: "I like coffee.", hsk: 2),
            ClipWord(hanzi: "咖啡", pinyin: "kā fēi", english: "coffee", sentence: "x", sentenceEnglish: "x"),
            ClipWord(hanzi: "茶", pinyin: "chá", english: "tea", sentence: "茶", sentenceEnglish: "Tea."),
        ]
        let quiz = ClipQuiz(clipTitle: "Coffee", words: words)
        XCTAssertEqual(quiz.words.count, 4)
        let qs = quiz.questions(count: 4, seed: 11)
        XCTAssertEqual(qs.count, 4)
        XCTAssertGreaterThan(Set(qs.map(\.kind)).count, 1)
        for q in qs {
            XCTAssertTrue(q.choices.contains { $0.id == q.answer }, "\(q.kind) \(q.answer)")
            if q.kind == .cloze { XCTAssertFalse(q.prompt.contains(q.answer)) }
            if q.kind == .tone { XCTAssertEqual(q.item?.syllables.count, 1) }
        }
    }
}

final class SessionTests: XCTestCase {
    func q(_ id: String) -> Question {
        Question(id: id, kind: .meaning, prompt: id, choices: [Choice(id: "a", label: "a"), Choice(id: "b", label: "b")],
                 answer: "a", item: PracticeItem(hanzi: id, pinyin: "x", english: id))
    }

    func testScoringComboAndPerfect() {
        var s = PracticeSession(mode: .listening, questions: (1...4).map { q("q\($0)") }, startedAt: Date(timeIntervalSince1970: 0))
        for _ in 0..<4 { s.record(.correct, given: "a"); s.advance() }
        XCTAssertTrue(s.isFinished)
        // 10 + 10 + (10+2) + (10+4) = 46, +20 perfect
        let r = s.result(now: Date(timeIntervalSince1970: 30))
        XCTAssertEqual(r.xp, 66)
        XCTAssertEqual(r.bestCombo, 4)
        XCTAssertEqual(r.stars, 3)
        XCTAssertEqual(r.duration, 30)
    }

    func testOneAnswerPerQuestionAndRequeue() {
        var s = PracticeSession(mode: .listening, questions: [q("q1"), q("q2")])
        s.record(.wrong, given: "b")
        XCTAssertEqual(s.record(.correct, given: "a"), 0)  // ignored
        s.requeueCurrentIfMissed()
        s.requeueCurrentIfMissed()
        XCTAssertEqual(s.questions.count, 3)
        s.advance(); s.record(.almost, given: "a"); s.advance()
        s.record(.correct, given: "a"); s.advance()
        XCTAssertTrue(s.isFinished)
        let r = s.result()
        XCTAssertEqual(r.total, 3)
        XCTAssertEqual(r.correct, 1)
        XCTAssertEqual(r.almost, 1)
        XCTAssertEqual(r.missed.map(\.hanzi), ["q1", "q2"])
        XCTAssertEqual(r.xp, 14)
    }

    func testAppend() {
        var s = PracticeSession(mode: .tones, questions: [])
        XCTAssertTrue(s.isFinished)
        s.append(q("t1"))
        XCTAssertEqual(s.current?.id, "t1")
    }
}
