import XCTest
@testable import IncentivesCore

final class IncentivesEngineTests: XCTestCase {
    var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    func date(_ day: Int, hour: Int = 12) -> Date {
        cal.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    func makeEngine() -> IncentivesEngine { IncentivesEngine(calendar: cal) }

    /// Earn enough XP on `day` to count for the streak (one finished new clip = 10 XP).
    func beActive(_ e: inout IncentivesEngine, on day: Int) {
        e.record(.clipFinished(clipID: "clip-\(day)"), now: date(day))
    }

    func testDayArithmetic() {
        let d = Day(year: 2026, month: 12, day: 31)
        XCTAssertEqual(d.adding(days: 1, calendar: cal), Day(year: 2027, month: 1, day: 1))
        XCTAssertEqual(d.days(to: Day(year: 2027, month: 1, day: 3), calendar: cal), 3)
        XCTAssertEqual(d.description, "2026-12-31")
    }

    func testXPForEvents() {
        var e = makeEngine()
        e.record(.wordAdded(hanzi: "你好"), now: date(1))
        XCTAssertEqual(e.state.totalXP, 5)
        e.record(.cardReviewed(hanzi: "你好", rating: 3, wasNew: true), now: date(1))
        XCTAssertEqual(e.state.totalXP, 5 + 5 + 3)
        e.record(.cardReviewed(hanzi: "你好", rating: 1, wasNew: false), now: date(1))
        XCTAssertEqual(e.state.totalXP, 15)
    }

    func testWatchXPAccumulatesAndCaps() {
        var e = makeEngine()
        e.record(.clipWatched(clipID: "a", seconds: 6), now: date(1))
        XCTAssertEqual(e.state.totalXP, 0)
        e.record(.clipWatched(clipID: "a", seconds: 6), now: date(1))
        XCTAssertEqual(e.state.totalXP, 1)
        e.record(.clipWatched(clipID: "a", seconds: 500), now: date(1))
        XCTAssertEqual(e.today(now: date(1)).watchXPByClip["a"], 10)
    }

    func testClipFinishedFirstTimeThenRewatch() {
        var e = makeEngine()
        e.record(.clipFinished(clipID: "a"), now: date(1))
        e.record(.clipFinished(clipID: "a"), now: date(1))
        XCTAssertEqual(e.state.totalXP, 13)
        XCTAssertEqual(e.state.stats.finishedClipIDs.count, 1)
    }

    func testStreakGrowsOnConsecutiveDays() {
        var e = makeEngine()
        beActive(&e, on: 1); beActive(&e, on: 2); beActive(&e, on: 3)
        XCTAssertEqual(e.state.streak.current, 3)
        XCTAssertEqual(e.state.streak.longest, 3)
        // A second activity on the same day doesn't double count.
        e.record(.clipFinished(clipID: "x"), now: date(3, hour: 18))
        XCTAssertEqual(e.state.streak.current, 3)
    }

    func testSmallActivityDoesNotCountForStreak() {
        var e = makeEngine()
        e.record(.wordAdded(hanzi: "好"), now: date(1)) // 5 XP < 10
        XCTAssertEqual(e.state.streak.current, 0)
        e.record(.wordAdded(hanzi: "很"), now: date(1))
        XCTAssertEqual(e.state.streak.current, 1)
    }

    func testMissedDayWithoutFreezeLosesStreak() {
        var e = makeEngine()
        beActive(&e, on: 1); beActive(&e, on: 2)
        let rewards = e.reconcile(now: date(4))
        XCTAssertEqual(rewards, [.streakLost(previous: 2)])
        XCTAssertEqual(e.state.streak.current, 0)
        beActive(&e, on: 4)
        XCTAssertEqual(e.state.streak.current, 1)
        XCTAssertEqual(e.state.streak.longest, 2)
    }

    func testFreezeEarnedAtSevenDaysAndSavesStreak() {
        var e = makeEngine()
        for d in 1...7 { beActive(&e, on: d) }
        XCTAssertEqual(e.state.streak.freezes, 1)
        // Miss day 8, come back on day 9.
        let rewards = e.reconcile(now: date(9))
        XCTAssertTrue(rewards.contains(.streakFreezeUsed(daysSaved: 1)))
        XCTAssertEqual(e.state.streak.freezes, 0)
        XCTAssertEqual(e.state.streak.current, 7)
        XCTAssertTrue(e.state.record(for: Day(date(8), calendar: cal)).frozen)
        // Reconcile is idempotent.
        XCTAssertEqual(e.reconcile(now: date(9)), [])
        beActive(&e, on: 9)
        XCTAssertEqual(e.state.streak.current, 8)
        XCTAssertNotNil(e.state.unlocked["freeze_1"])
    }

    func testFreezesCappedAtMax() {
        var e = makeEngine()
        for d in 1...28 { beActive(&e, on: d) }
        XCTAssertEqual(e.state.streak.freezes, 2)
    }

    func testStreakAtRiskState() {
        var e = makeEngine()
        beActive(&e, on: 1)
        XCTAssertFalse(e.isStreakAtRisk(now: date(1)))
        XCTAssertTrue(e.isStreakAtRisk(now: date(2)))
        XCTAssertEqual(e.xpNeededForStreakToday(now: date(2)), 10)
    }

    func testDailyGoalBonusOnce() {
        var e = makeEngine()
        e.setDailyGoal(xp: 20, now: date(1))
        var rewards: [Reward] = []
        for i in 0..<4 { rewards += e.record(.cardReviewed(hanzi: "\(i)", rating: 3, wasNew: false), now: date(1)) }
        XCTAssertTrue(rewards.contains(.dailyGoalMet(goalXP: 20)))
        XCTAssertEqual(e.state.totalXP, 20 + 10)
        let more = e.record(.cardReviewed(hanzi: "x", rating: 3, wasNew: false), now: date(1))
        XCTAssertFalse(more.contains(.dailyGoalMet(goalXP: 20)))
        XCTAssertEqual(e.state.stats.goalDaysMet, 1)
    }

    func testLevels() {
        XCTAssertEqual(Levels.level(forXP: 0), 1)
        XCTAssertEqual(Levels.level(forXP: 49), 1)
        XCTAssertEqual(Levels.level(forXP: 50), 2)
        XCTAssertEqual(Levels.level(forXP: 150), 3)
        let info = Levels.info(forXP: 100)
        XCTAssertEqual(info.level, 2)
        XCTAssertEqual(info.xpIntoLevel, 50)
        XCTAssertEqual(info.xpForLevel, 100)
    }

    func testLevelUpReward() {
        var e = makeEngine()
        var rewards: [Reward] = []
        for i in 0..<5 { rewards += e.record(.clipFinished(clipID: "c\(i)"), now: date(1)) }
        XCTAssertTrue(rewards.contains { if case .levelUp(2, _) = $0 { return true } else { return false } })
    }

    func testSyncDeckKnownWordsHSKAndMilestones() {
        var e = makeEngine()
        var words = (0..<12).map { DeckWordSummary(hanzi: "w\($0)", hsk: 1, isMature: true) }
        words.append(DeckWordSummary(hanzi: "learning", hsk: 2, isMature: false))
        words.append(DeckWordSummary(hanzi: "w0", hsk: 1, isMature: true)) // duplicate ignored
        let rewards = e.syncDeck(words, now: date(1))
        XCTAssertEqual(e.state.deck.wordsKnown, 12)
        XCTAssertEqual(e.state.deck.totalCards, 13)
        XCTAssertEqual(e.hskProgress[0].known, 12)
        XCTAssertEqual(e.hskProgress[1].learning, 1)
        XCTAssertTrue(rewards.contains(.wordsKnownMilestone(Milestones.all[0])))
        XCTAssertNotNil(e.state.unlocked["known_10"])
        XCTAssertEqual(e.nextMilestone?.words, 25)
        // Same deck again: no repeat rewards.
        XCTAssertEqual(e.syncDeck(words, now: date(1)), [])
    }

    func testHSKCompleteAndEstimate() {
        var e = makeEngine()
        let words = (0..<150).map { DeckWordSummary(hanzi: "h\($0)", hsk: 1, isMature: true) }
        let rewards = e.syncDeck(words, now: date(1))
        XCTAssertTrue(rewards.contains(.hskLevelComplete(level: 1)))
        XCTAssertEqual(e.estimatedHSKLevel, 1)
        XCTAssertNotNil(e.state.unlocked["hsk1_done"])
    }

    func testPerfectDayEarlyBirdNightOwl() {
        var e = makeEngine()
        for i in 0..<20 { e.record(.cardReviewed(hanzi: "\(i)", rating: 3, wasNew: false), now: date(1, hour: 6)) }
        XCTAssertEqual(e.state.stats.perfectDays, 1)
        XCTAssertEqual(e.state.stats.earlyBirdDays, 1)
        e.record(.cardReviewed(hanzi: "z", rating: 3, wasNew: false), now: date(1, hour: 23))
        XCTAssertEqual(e.state.stats.nightOwlDays, 1)
        XCTAssertNotNil(e.state.unlocked["perfect_day"])
    }

    func testStateRoundTripsThroughJSON() throws {
        var e = makeEngine()
        for d in 1...3 { beActive(&e, on: d) }
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601
        let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
        let data = try enc.encode(e.state)
        XCTAssertTrue(String(decoding: data, as: UTF8.self).contains("\"2026-12-03\""))
        let back = try dec.decode(IncentivesState.self, from: data)
        XCTAssertEqual(back, e.state)
    }

    func testAchievementIDsUnique() {
        let ids = AchievementCatalog.all.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)
    }
}
