// Checks the picker's rules, then plays the bundled clips through for made-up learners whose known words grow.
//   tools/reel-order-check/run.sh [-v]
import Foundation

func check(_ ok: Bool, _ what: String) { if !ok { print("FAIL: \(what)"); exit(1) } }
typealias Reel = ReelPicker.Reel
func reel(_ code: String, _ words: String, user: String? = nil, pace: Double = 3, fun: Int = 2, opening: Int? = nil, traits: Set<String> = []) -> Reel {
    Reel(code: code, user: user ?? code, words: Set(words.map(String.init)), pace: pace, fun: fun, opening: opening, traits: traits)
}

// The rules, on tiny reels where every letter is a word.
let some = ReelPicker.Learner(heard: [Set("abcd".map(String.init))])
check(ReelPicker.plan(3, from: [reel("x", "ab"), reel("second", "pqrstuvwxyz", opening: 2), reel("first", "p", opening: 1)], for: .init()) == ["first", "second", "x"], "the opening comes first, in its own order")
check(ReelPicker.plan(1, from: [reel("strange", "mnopqr"), reel("builds", "abcxy")], for: some) == ["builds"], "a reel that reuses heard words comes before one that is all new")
check(ReelPicker.plan(1, from: [reel("flood", "abcdefghijklmn"), reel("few", "abcdmn")], for: some) == ["few"], "few new words before many")
let failing = ReelPicker.Learner(heard: [Set(["a", "b"])], cards: [.init(word: "a", strength: 0.35, practising: true)])
check(ReelPicker.plan(1, from: [reel("other", "bxy"), reel("card", "axy")], for: failing) == ["card"], "a word from the flashcards brings its reel forward")
check(ReelPicker.plan(1, from: [reel("fast", "abxy", pace: 5), reel("slow", "abxy")], for: some) == ["slow"], "too fast goes later")
check(ReelPicker.plan(3, from: [reel("a1", "abxy", user: "a"), reel("a2", "abxz", user: "a"), reel("b1", "abwz", user: "b", fun: 1)], for: some)[1] == "b1", "not one creator twice in a row")
check(ReelPicker.plan(9, from: [reel("x", ""), reel("y", "ab")], for: .init()).count == 2, "runs out quietly")
// What they do on screen.
func view(_ trait: String, _ seconds: Double, of length: Double = 20, saved: Bool = false) -> ReelPicker.View { .init(traits: [trait], seconds: seconds, length: length, saved: saved) }
check(view("x", 1).liking == -1 && view("x", 0, of: 0).liking == -1, "a skip is a dislike")
check(view("x", 10).liking < view("x", 20).liking && view("x", 20).liking < view("x", 40).liking, "halfway, finished, watched again: each says more")
check(view("x", 20).liking < view("x", 60, of: 60).liking, "finishing a long one says more")
check(view("x", 20).liking < view("x", 20, saved: true).liking, "saving a word says more")
check(!view("x", 2.5, of: 3).skipped, "a very short reel watched through isn't a skip")
let pair = [reel("cartoon", "abxy", traits: ["cartoon"]), reel("teacher", "abxy", traits: ["teacher"])]
func fan(_ views: [ReelPicker.View]) -> ReelPicker.Learner { .init(heard: [Set(["a", "b", "c", "d"])], views: views) }
check(ReelPicker.plan(1, from: pair, for: fan([view("teacher", 1), view("cartoon", 40)])) == ["cartoon"], "more of what they watch, less of what they skip")
check(ReelPicker.plan(1, from: pair, for: fan([view("cartoon", 1), view("teacher", 40)])) == ["teacher"], "and the other way round")
check(ReelPicker.plan(1, from: pair, for: fan([view("cartoon", 20)])) == ["teacher"], "a kind not met yet gets a try")
let mixed = fan([.init(traits: ["cartoon", "panda"], seconds: 40, length: 20), .init(traits: ["cartoon", "phone"], seconds: 1, length: 20), .init(traits: ["cartoon", "panda"], seconds: 40, length: 20)]).taste
check(mixed.interest(in: reel("p", "", traits: ["panda"])) > 0.2 && mixed.interest(in: reel("c", "", traits: ["phone"])) < -0.2, "the panda gets the credit and the phone the blame")
check(abs(mixed.interest(in: reel("c", "", traits: ["cartoon"]))) < 0.2, "what both had gets neither")
let lovedFlood = reel("flood", "mnopqrstuvwxyz", traits: ["cartoon"])
check(ReelPicker.plan(1, from: (0..<12).map { reel("fits\($0)", "abxy") } + [lovedFlood], for: fan([view("cartoon", 40)])) != ["flood"], "far too hard stays out, however much they like that kind")
check(ReelPicker.traits(user: "u", seconds: 5, about: "A little girl (at last) eats (cartoon, food)") == ["@u", "#short", "cartoon", "food"], "topics come from the brackets")
check(ReelPicker.telling([["cartoon", "food"], ["cartoon"]]) == ["cartoon": 0, "food": 0.5], "what every reel has says nothing")
check(ReelPicker.plan(1, from: [reel("dull", "abxy", fun: 1), reel("fun", "wxyz", fun: 3)], for: some, hook: true) == ["fun"], "after skips, fun wins")
check(ReelPicker.plan(1, from: [reel("start", "abxy", fun: 1, opening: 1), reel("fun", "abwz", fun: 3)], for: some, hook: true) == ["fun"], "and may break into the opening")
// Loved reels coming back.
let now = Date(timeIntervalSince1970: 1_800_000_000)
func past(_ code: String, _ words: String, days: Double = 4, seconds: Double = 40, finished: Bool = true) -> ReelPicker.Past {
    .init(reel: reel(code, words), view: view("x", seconds), date: now - days * 86_400, finished: finished)
}
func comeback(_ fresh: [Reel], _ past: [ReelPicker.Past], after last: [Reel] = [], for learner: ReelPicker.Learner = some) -> String? { ReelPicker.next(from: fresh, past: past, for: learner, after: last, now: now) }
let hard = reel("hard", "mnopqrstuvwxyz", fun: 1), good = reel("good", "abxy", fun: 3)
check(comeback([hard], [past("loved", "abcd")]) == "loved", "a loved reel beats a new one that is far too hard")
check(comeback([good], [past("loved", "abcd", days: 2.1)]) == "good", "a good new one beats a loved one from two days ago")
check(comeback([hard], [past("loved", "abcd")], after: [reel("loved0", "a"), reel("n", "b")]) == "loved" && comeback([hard], [past("loved", "abcd"), past("other", "abcd")], after: [reel("other", "a"), reel("n", "b")]) == "hard", "never two close together")
check(comeback([hard], [past("today", "abcd", days: 0.5)]) == "hard", "not too soon")
check(comeback([hard], [past("halfway", "abcd", seconds: 5), past("skipped since", "abcd", finished: false)]) == "hard", "only what they liked")
check(comeback([], [past("today", "abcd", days: 0.5)]) == "today" && comeback([], []) == nil, "with nothing new left, one from today")
check(comeback([], [past("today", "abcd", days: 0.5)], after: [reel("today", "abcd")]) == nil, "never one that is already waiting")
check(comeback([reel("first", "mnopqrstuvwxyz", opening: 1)], [past("loved", "abcd")]) == "first", "the opening isn't interrupted")
let due = ReelPicker.Learner(heard: [Set("abcd".map(String.init))], cards: [.init(word: "a", strength: 0.8, practising: true)])
check(comeback([hard], [past("plain", "bcd"), past("card", "acd")], for: due) == "card", "the one with a flashcard to review comes back first")
check(ReelPicker.known(["a", "b", "c", "d"], by: .init(heard: [["a", "b"], ["b"]], cards: [.init(word: "c", strength: 0.8, practising: false)])) == 2, "known: heard twice or reviewed")
// What the settings screen says about their viewing.
var utc = Calendar(identifier: .gregorian)
utc.timeZone = .gmt
let noon = utc.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 12))!
func watch(_ hours: Double, _ seconds: Double) -> ViewingStats.Watch { .init(seconds: seconds, length: 20, date: noon + hours * 3600) }
let stats = ViewingStats([watch(0, 30), watch(0.1, 1), watch(5, 29), watch(24, 60), watch(72, 60)], now: noon + 73 * 3600, calendar: utc)
check(stats.visits == 4 && stats.reels == 5 && stats.minutes == 3 && stats.skipped == 1, "visits, reels, minutes and skips: \(stats)")
check(stats.days == 2 && stats.cameBack == 1, "back the next day on one of two days, and today is still open: \(stats)")
print("rules passed")

let verbose = CommandLine.arguments.contains("-v")
let clips = try JSONDecoder().decode(Manifest.self, from: Data(contentsOf: URL(filePath: CommandLine.arguments[1]))).clips
let reels = clips.map { Reel($0) }
let byCode = Dictionary(uniqueKeysWithValues: reels.map { ($0.code, $0) }), titles = Dictionary(uniqueKeysWithValues: clips.map { ($0.id, $0.title) })

// The feed itself, swiped through twice: it plans five ahead and keeps the next one, as the screen does.
let history = FeedHistory(file: nil)
var feed = history.next(5, from: clips)
for at in 0..<clips.count * 2 {
    history.record(feed[at], seconds: at % 3 == 0 ? 0.5 : 20, length: 20, swiped: true)
    feed.removeSubrange((at + 3)...)   // now at + 1 is on screen and at + 2 is next
    feed += history.next(5, from: clips, after: Array(feed[(at + 1)...]), before: Array(feed[...at].suffix(3)))
}
check(Set(feed.prefix(clips.count).map(\.id)).count == clips.count, "every clip once before any comes again")
check(Set(feed[clips.count..<clips.count * 2].map(\.id)).count == clips.count, "and once in the second round, skipped or not")
check(zip(feed, feed.dropFirst()).allSatisfy { $0.id != $1.id }, "never the same clip twice in a row")
check(FeedHistory(file: nil).next(5, from: Array(clips.prefix(1))).count == 5 && FeedHistory(file: nil).next(5, from: []).isEmpty, "one clip or none is fine")
print("feed passed: \(reels.count) clips, \(reels.reduce(into: Set<String>()) { $0.formUnion($1.words) }.count) different words")

/// How the learner uses the app besides watching: one day passes every five reels.
enum Habit { case watches, savesTwo(Rating) }

/// Watches everything. `choose` names the next reel.
@discardableResult
func play(_ name: String, before: Set<String> = [], habit: Habit = .watches, show: Bool = false, quiet: Bool = false,
          choose: ([Reel], ReelPicker.Learner, [Reel]) -> Reel) -> (new: [Int], met: [Double]) {
    let fsrs = FSRS()
    var left = reels, seen: [Reel] = [], cards: [String: Card] = [:], met = before, now = Date(timeIntervalSince1970: 1_800_000_000)
    var metShare: [Double] = [], new: [Int] = []
    while !left.isEmpty {
        let deck = cards.values.map { card in
            var flashcard = ReelPicker.Flashcard(card)
            flashcard.practising = card.state != .review || card.due <= now
            return flashcard
        }
        let learner = ReelPicker.Learner(before: before, heard: seen.map(\.words), cards: deck)
        let next = choose(left, learner, seen)
        left.removeAll { $0.code == next.code }
        let fresh = next.words.subtracting(met)
        metShare.append(1 - Double(fresh.count) / Double(max(1, next.words.count)))
        new.append(fresh.count)
        if show {
            print(String(format: "%3d  %3.0f%% met  %2d new  ", seen.count + 1, metShare.last! * 100, fresh.count) + "\(titles[next.code]!)  [\(fresh.sorted().prefix(8).joined(separator: " "))]")
        }
        met.formUnion(next.words)
        seen.append(next)
        if case .savesTwo(let rating) = habit {
            for word in fresh.sorted().prefix(2) { cards[word] = Card(hanzi: word, pinyin: "", english: "") }
            if seen.count % 5 == 0 {
                now += 86_400
                for card in cards.values where card.due <= now || card.state == .new { cards[card.hanzi] = fsrs.next(card, rating: rating, now: now) }
            }
        }
    }
    func row(_ range: Range<Int>) -> String {
        let part = range.clamped(to: 0..<new.count)
        guard !part.isEmpty else { return "" }
        return String(format: "  %.1f (%.0f%%)", Double(new[part].reduce(0, +)) / Double(part.count), metShare[part].reduce(0, +) / Double(part.count) * 100)
    }
    if !quiet { print(name.padding(toLength: 46, withPad: " ", startingAt: 0) + stride(from: 0, to: new.count, by: 10).map { row($0..<$0 + 10) }.joined()) }
    return (new, metShare)
}

let picker: ([Reel], ReelPicker.Learner, [Reel]) -> Reel = { byCode[ReelPicker.plan(1, from: $0, for: $1, after: $2)[0]]! }
let hsk1 = Set(clips.flatMap(\.segments).flatMap(\.words).filter { $0.hsk == 1 }.map(\.hanzi))
print("\nNew words a reel, and the share of its words met before, for each ten reels:")
play("Picker, only watches", show: verbose, choose: picker)
play("Picker, saves 2 words a reel, reviews go well", habit: .savesTwo(.good), choose: picker)
play("Picker, saves 2 words a reel, keeps failing", habit: .savesTwo(.again), choose: picker)
play("Picker, knows HSK 1 already", before: hsk1, choose: picker)
var dice = SystemRandomNumberGenerator()
let shuffles = (0..<30).map { _ in play("", quiet: true) { left, _, _ in left.randomElement(using: &dice)! }.new }
print("For comparison, any order (30 tries)".padding(toLength: 46, withPad: " ", startingAt: 0) + stride(from: 0, to: reels.count, by: 10).map { from in
    let part = shuffles.flatMap { $0[from..<min(from + 10, reels.count)] }
    return String(format: "  %.1f      ", Double(part.reduce(0, +)) / Double(part.count))
}.joined())
