import XCTest
@testable import OnboardingCore

final class PinyinTests: XCTestCase {
    func testToneReading() {
        XCTAssertEqual(Pinyin.tone(of: "mā"), .first)
        XCTAssertEqual(Pinyin.tone(of: "má"), .second)
        XCTAssertEqual(Pinyin.tone(of: "hǎo"), .third)
        XCTAssertEqual(Pinyin.tone(of: "lǜ"), .fourth)
        XCTAssertEqual(Pinyin.tone(of: "ma"), .neutral)
        XCTAssertEqual(Pinyin.tone(of: "hao3"), .third)
        XCTAssertEqual(Pinyin.tone(of: "a\u{030C}"), .third, "decomposed input")
        XCTAssertEqual(Pinyin.tones(of: "duì bu qǐ"), [.fourth, .neutral, .third])
    }

    func testStrip() {
        XCTAssertEqual(Pinyin.stripTones("nǐ hǎo"), "ni hao")
        XCTAssertEqual(Pinyin.stripTones("Lǜ"), "Lü")
        XCTAssertEqual(Pinyin.stripTones("xie4"), "xie")
    }

    func testMarkPlacement() {
        XCTAssertEqual(Pinyin.apply(.third, to: "hao"), "hǎo")
        XCTAssertEqual(Pinyin.apply(.fourth, to: "gui"), "guì")      // last vowel
        XCTAssertEqual(Pinyin.apply(.first, to: "liu"), "liū")
        XCTAssertEqual(Pinyin.apply(.second, to: "zhou"), "zhóu")    // ou -> o
        XCTAssertEqual(Pinyin.apply(.fourth, to: "xie"), "xiè")      // e wins
        XCTAssertEqual(Pinyin.apply(.fourth, to: "lv"), "lǜ")        // v -> ü
        XCTAssertEqual(Pinyin.apply(.neutral, to: "ma"), "ma")
        XCTAssertEqual(Pinyin.apply(.first, to: "mǎ"), "mā", "re-marks already marked input")
        XCTAssertEqual(Pinyin.apply(.third, to: "Ai"), "Ǎi")
    }

    func testRoundTripEveryTone() {
        for base in ["ma", "shi", "guo", "lüe", "er"] {
            for t in Tone.full {
                XCTAssertEqual(Pinyin.tone(of: Pinyin.apply(t, to: base)), t, "\(base) \(t)")
            }
        }
    }
}

final class ToneTests: XCTestCase {
    func testCurvesNormalised() {
        for t in Tone.allCases {
            XCTAssertGreaterThanOrEqual(t.curve.count, 2)
            for p in t.curve { XCTAssert((0...1).contains(p.x) && (0...1).contains(p.y)) }
        }
        XCTAssertEqual(Tone.first.curve.first?.y, 1)
        XCTAssertEqual(Tone.fourth.curve.last?.y, 0)
    }

    func testMaExamplesMatchTone() {
        for t in Tone.allCases { XCTAssertEqual(Pinyin.tone(of: t.maExample.pinyin), t) }
    }
}

final class ContentTests: XCTestCase {
    func testStarterDeck() {
        XCTAssertEqual(StarterDeck.words.count, 10)
        XCTAssertEqual(Set(StarterDeck.words.map(\.hanzi)).count, 10, "unique hanzi")
        XCTAssertEqual(StarterDeck.words(in: .greetings).count, 5)
        XCTAssertEqual(StarterDeck.words(in: .numbers).count, 5)
        let tones = Set(StarterDeck.words.flatMap(\.tones))
        XCTAssertEqual(tones, Set(Tone.allCases), "deck covers all five tones")
        for w in StarterDeck.words {
            XCTAssertEqual(w.tones.count, w.hanzi.count, "one syllable per character: \(w.hanzi)")
            XCTAssertFalse(w.pinyinJoined.contains(" "))
        }
    }

    func testGoalsMatchIncentivesPresets() {
        XCTAssertEqual(DailyGoal.allCases.map(\.xp), [20, 50, 100, 150])
        XCTAssertEqual(DailyGoal.recommended, .regular)
    }

    func testPlacement() {
        XCTAssertTrue(Placement.zero.runsPrimer)
        XCTAssertFalse(Placement.pinyin.runsPrimer)
        XCTAssertEqual(Placement.conversational.startingLevel, 3)
    }
}

final class QuizTests: XCTestCase {
    func testToneQuestionsDeterministicAndValid() {
        let a = QuizBuilder.toneQuestions(count: 6, seed: 42)
        let b = QuizBuilder.toneQuestions(count: 6, seed: 42)
        XCTAssertEqual(a, b)
        XCTAssertEqual(a.count, 6)
        XCTAssertEqual(Set(a.prefix(4).map(\.answer)), Set(Tone.full), "ma set first")
        for q in a { XCTAssertTrue(q.choices.contains(q.answer)) }
    }

    func testWordQuestions() {
        let qs = QuizBuilder.wordQuestions(optionCount: 3, seed: 3)
        XCTAssertEqual(qs.count, 10)
        for q in qs {
            XCTAssertEqual(q.choices.count, 3)
            XCTAssertEqual(Set(q.choices).count, 3)
            XCTAssertEqual(q.choices.filter { $0 == q.answer }.count, 1)
        }
    }

    func testScore() {
        var s = QuizScore()
        XCTAssertEqual(s.fraction, 0)
        s.record(correct: true); s.record(correct: true); s.record(correct: false); s.record(correct: true)
        XCTAssertEqual(s.correct, 3); XCTAssertEqual(s.answered, 4)
        XCTAssertEqual(s.bestStreak, 2); XCTAssertEqual(s.streak, 1)
        XCTAssertEqual(s.fraction, 0.75)
        XCTAssertFalse(s.verdict.isEmpty)
    }
}

final class DrillTests: XCTestCase {
    func testMixedDrill() {
        let d = DrillBuilder.mixedDrill(single: 4, pairs: 3, patterns: 3, seed: 9)
        XCTAssertEqual(d.count, 10)
        XCTAssertEqual(d.map(\.kind), Array(repeating: .singleTone, count: 4) + Array(repeating: .minimalPair, count: 3) + Array(repeating: .tonePair, count: 3))
        XCTAssertEqual(Set(d.map(\.id)).count, d.count)
        for q in d {
            XCTAssertTrue(q.choices.indices.contains(q.answerIndex))
            XCTAssertEqual(Set(q.choices.map(\.label)).count, q.choices.count, "distinct choices")
            switch q.kind {
            case .singleTone:
                XCTAssertEqual(q.choices.count, 4)
                XCTAssertEqual(q.answer.label, q.pinyin)
            case .minimalPair:
                XCTAssertEqual(q.choices.count, 2)
                XCTAssertEqual(q.answer.label, q.pinyin)
                XCTAssertNotEqual(Pinyin.stripTones(q.choices[0].label) == Pinyin.stripTones(q.choices[1].label) ? q.choices[0].tones : [], q.choices[1].tones)
            case .tonePair:
                XCTAssertEqual(q.choices.count, 4)
            }
        }
        XCTAssertEqual(d, DrillBuilder.mixedDrill(single: 4, pairs: 3, patterns: 3, seed: 9))
    }

    func testMinimalPairsDifferOnlyByTone() {
        for p in DrillBuilder.minimalPairs {
            XCTAssertEqual(Pinyin.stripTones(p.a.1), Pinyin.stripTones(p.b.1))
            XCTAssertNotEqual(p.a.1, p.b.1)
        }
    }
}

final class FirstReelTests: XCTestCase {
    let clips = [
        ClipCandidate(id: "a", title: "Hello", level: 1, duration: 13, words: ["你好", "你", "好", "吗"]),
        ClipCandidate(id: "b", title: "Numbers", level: 1, duration: 20, words: ["一", "二", "三", "五", "十"]),
        ClipCandidate(id: "c", title: "Hard", level: 4, duration: 8, words: ["一", "二", "三", "五", "十", "谢谢"]),
    ]

    func testPicksMostFamiliarWithinLevel() {
        let pick = FirstReelRecommender.pick(from: clips, known: StarterDeck.words.map(\.hanzi))
        XCTAssertEqual(pick?.clip.id, "b")
        XCTAssertEqual(pick?.familiarWords, ["一", "二", "三", "五", "十"])
        XCTAssertEqual(pick?.coverage, 1)
    }

    func testCharactersOfKnownWordsCount() {
        let pick = FirstReelRecommender.pick(from: [clips[0]], known: ["你好"])
        XCTAssertEqual(pick?.familiarWords, ["你好", "你", "好"])
    }

    func testFallsBackWhenNothingEligible() {
        XCTAssertEqual(FirstReelRecommender.pick(from: [clips[2]], known: [])?.clip.id, "c")
        XCTAssertNil(FirstReelRecommender.pick(from: [], known: []))
    }
}

final class FlowTests: XCTestCase {
    func testHappyPathBeginner() {
        var f = OnboardingFlow()
        XCTAssertEqual(f.step, .welcome)
        XCTAssertTrue(f.advance())
        XCTAssertEqual(f.step, .placement)
        XCTAssertFalse(f.advance(), "needs a placement")
        f.placement = .zero
        XCTAssertTrue(f.advance())
        XCTAssertFalse(f.advance(), "needs a motivation")
        f.toggle(.travel); f.toggle(.media); f.toggle(.media)
        XCTAssertTrue(f.advance())
        XCTAssertFalse(f.advance(), "needs a goal")
        f.dailyGoal = .serious
        XCTAssertTrue(f.advance())
        XCTAssertEqual(f.step, .pinyinIntro)
        XCTAssertTrue(f.advance())
        XCTAssertEqual(f.step, .tones)
        XCTAssertFalse(f.advance(), "must hear all four tones")
        Tone.full.forEach { f.markHeard($0) }
        XCTAssertTrue(f.advance())
        XCTAssertEqual(f.step, .toneDrill)
        f.toneScore.record(correct: true)
        XCTAssertTrue(f.advance())
        XCTAssertEqual(f.step, .starterDeck)
        f.toggleWord("十")
        XCTAssertTrue(f.advance())
        XCTAssertEqual(f.step, .wordQuiz)
        XCTAssertTrue(f.advance())
        XCTAssertTrue(f.isFinished)
        XCTAssertEqual(f.progress, 1)
        XCTAssertFalse(f.advance())
        XCTAssertFalse(f.canGoBack)

        let r = f.result(now: Date(timeIntervalSince1970: 0))
        XCTAssertEqual(r.placement, .zero)
        XCTAssertEqual(r.motivations, [.travel])
        XCTAssertEqual(r.dailyGoal, .serious)
        XCTAssertEqual(r.starterWords.count, 9)
        XCTAssertFalse(r.skippedPrimer)
        XCTAssertEqual(r.toneScore.correct, 1)
    }

    func testPinyinReaderSkipsPrimerAutomatically() {
        var f = OnboardingFlow()
        f.advance(); f.placement = .pinyin; f.advance(); f.toggle(.work); f.advance(); f.dailyGoal = .casual
        f.advance()
        XCTAssertEqual(f.step, .starterDeck)
        XCTAssertTrue(f.result().skippedPrimer)
        f.back()
        XCTAssertEqual(f.step, .dailyGoal)
        XCTAssertFalse(f.result().skippedPrimer)
        f.wantsPrimer = true
        f.advance()
        XCTAssertEqual(f.step, .pinyinIntro)
    }

    func testSkipFromInsidePrimer() {
        var f = OnboardingFlow()
        f.skipPrimer()
        XCTAssertEqual(f.step, .welcome, "no-op outside primer")
        f.advance(); f.placement = .someWords; f.advance(); f.toggle(.curious); f.advance(); f.dailyGoal = .regular; f.advance(); f.advance()
        XCTAssertEqual(f.step, .tones)
        f.skipPrimer()
        XCTAssertEqual(f.step, .starterDeck)
        XCTAssertTrue(f.result().skippedPrimer)
    }

    func testStarterDeckNeedsOneWord() {
        var f = OnboardingFlow()
        f.advance(); f.placement = .conversational; f.advance(); f.toggle(.work); f.advance(); f.dailyGoal = .intense; f.advance()
        StarterDeck.words.forEach { f.toggleWord($0.hanzi) }
        XCTAssertFalse(f.canAdvance)
        f.toggleWord("你好")
        XCTAssertTrue(f.canAdvance)
    }

    func testProgressMonotonic() {
        var f = OnboardingFlow()
        f.placement = .zero; f.toggle(.travel); f.dailyGoal = .regular
        Tone.full.forEach { f.markHeard($0) }
        var last = -1.0
        repeat {
            XCTAssertGreaterThanOrEqual(f.progress, last)
            last = f.progress
        } while f.advance()
        XCTAssertTrue(f.isFinished)
    }

    func testCodableAndReset() throws {
        var f = OnboardingFlow()
        f.advance(); f.placement = .zero
        let data = try JSONEncoder().encode(f)
        XCTAssertEqual(try JSONDecoder().decode(OnboardingFlow.self, from: data), f)
        f.reset()
        XCTAssertEqual(f, OnboardingFlow())
        let r = try JSONEncoder().encode(f.result())
        XCTAssertNoThrow(try JSONDecoder().decode(OnboardingResult.self, from: r))
    }
}
