import Foundation

/// Chooses the next reel in the steps Meta and TikTok describe for their feeds, all on the phone:
/// what this learner can follow makes a shortlist, what they watch and skip orders it, then variety.
/// Likes and view counts play no part.
/// No app types in here, so tools/reel-order-check can run it on the Mac.
enum ReelPicker {
    struct Reel {
        var code: String
        var user: String
        /// Every different Chinese word that is said.
        var words: Set<String>
        /// Syllables a second (`SpeechPace`).
        var pace: Double?
        /// 1 to 3, judged by watching it.
        var fun: Int
        /// Place in the hand-ordered start, which needs no knowledge of the learner.
        var opening: Int?
        /// What it is like (`traits`), to compare with what they enjoyed.
        var traits: Set<String> = []
    }

    /// Creator, length, and its topics: the words in brackets at the end of its description, or without those its telling words.
    static func traits(user: String, seconds: Double, about: String) -> Set<String> {
        let topics = about.hasSuffix(")") ? about.lastIndex(of: "(").map { about[$0...] } : nil
        let words = (topics ?? about[...]).lowercased().split { !$0.isLetter }.map(String.init).filter { $0.count > 3 && !plain.contains($0) }
        return Set(words + ["@" + user, seconds < 20 ? "#short" : seconds < 45 ? "#middling" : "#long"])
    }
    private static let plain: Set<String> = ["about", "after", "been", "does", "doesn", "first", "from", "have", "into", "like", "long", "once", "says",
                                             "someone", "that", "their", "them", "then", "they", "this", "until", "very", "what", "when", "where", "while", "will", "with", "would", "your"]

    /// One reel that was on screen.
    struct View {
        var traits: Set<String>
        var seconds: Double, length: Double
        /// A word from it went into the deck.
        var saved = false

        var skipped: Bool { seconds < 3 && seconds < length * 0.6 }
        /// How much they liked it, -1 to 1, from what they did: skipped, left halfway, finished, watched again.
        var liking: Double {
            guard !skipped, length > 0 else { return -1 }
            let share = seconds / length
            return min(1, share - 0.5 + (share >= 0.9 ? min(length, 60) / 120 : 0) + (saved ? 0.5 : 0))   // finishing a long one says more
        }
    }

    /// How much each trait tells reels apart, 0 to 1: next to nothing when most of the library has it, as "cartoon" does.
    static func telling(_ reels: [Set<String>]) -> [String: Double] {
        reels.joined().reduce(into: [String: Double]()) { $0[$1, default: 0] += 1 }.mapValues { 1 - $0 / Double(reels.count) }
    }

    /// What they enjoy, from their views, oldest first. Recent ones count most: half as much after 34 reels.
    /// Each trait gets its own share of the credit, so a loved panda doesn't make every cartoon loved.
    struct Taste {
        private var worth: [String: Double] = [:], met: [String: Double] = [:]

        init(_ views: [View] = [], telling: [String: Double] = [:]) {
            guard !views.isEmpty else { return }
            let seen = views.reversed().enumerated().map { (weight: pow(0.98, Double($0)), view: $1) }
            let usual = seen.reduce(0) { $0 + $1.weight * $1.view.liking } / seen.reduce(0) { $0 + $1.weight }
            for (weight, view) in seen { for trait in view.traits { met[trait, default: 0] += weight * (telling[trait] ?? 1) } }
            for _ in 0..<3 {   // each pass explains what the other traits left over
                var left: [String: Double] = [:]
                for (weight, view) in seen {
                    let miss = view.liking - usual - interest(view.traits)
                    for trait in view.traits { left[trait, default: 0] += weight * (telling[trait] ?? 1) * (miss + (worth[trait] ?? 0)) }
                }
                worth = left.reduce(into: [:]) { $0[$1.key] = 0.5 * (worth[$1.key] ?? 0) + 0.5 * $1.value / (2 + met[$1.key]!) }
            }
        }

        /// How much more or less than usual they should like it, near 0 while little is known.
        func interest(in reel: Reel) -> Double { interest(reel.traits) }
        private func interest(_ traits: Set<String>) -> Double { traits.reduce(0) { $0 + (worth[$1] ?? 0) } }
        /// How much is still unknown about its kind, 0 to 1: a reason to try it.
        func unknown(_ reel: Reel) -> Double { reel.traits.reduce(0) { $0 + 1 / (1 + (met[$1] ?? 0)) } / Double(max(1, reel.traits.count)) }
    }

    /// A word in the learner's deck.
    struct Flashcard: Equatable {
        var word: String
        /// How well the reviews say it is known, 0 to 1.
        var strength: Double
        /// New, being learned, or due for review.
        var practising: Bool
    }

    struct Learner {
        /// How well each word is known, 0 to 1. A word that isn't here has never been met.
        var knows: [String: Double] = [:]
        /// Words saved or due for review: hearing them in a reel is worth more.
        var practising: Set<String> = []
        /// The best speed for them.
        var pace = 3.0
        var taste = Taste()
        /// Reels that have been on screen, counting those planned before this one.
        var place = 0

        /// `before`: words they said they knew or ticked off in Study. `heard`: the words of each reel watched to the end.
        init(before: Set<String> = [], heard reels: [Set<String>] = [], cards: [Flashcard] = [], pace: Double = 3, views: [View] = [], telling: [String: Double] = [:]) {
            for word in before { knows[word] = 0.7 }
            for words in reels { heard(words) }
            // Their own answers count for more than what they have heard.
            for card in cards { knows[card.word] = card.strength }
            practising = Set(cards.filter(\.practising).map(\.word))
            self.pace = pace
            taste = Taste(views, telling: telling)
            place = views.count
        }

        /// Hearing a word in a reel to the end. Never enough on its own to know it for sure.
        mutating func heard(_ words: Set<String>) {
            place += 1
            for word in words {
                let now = knows[word] ?? 0
                if now < 0.9 { knows[word] = now + (0.9 - now) * 0.4 }
            }
        }
    }

    /// New words a reel should bring: enough to learn something, few enough to follow it.
    static let newWords = 2...4

    /// Reels right for the level that may compete on being enjoyed. More makes the feed more fun and less of a course.
    static let shortlist = 40

    /// How well it teaches. Higher is better for this learner right now. Change the numbers here to change the order.
    static func score(_ reel: Reel, for learner: Learner, after last: [Reel] = []) -> Double {
        guard !reel.words.isEmpty else { return -10 }
        let known = reel.words.map { learner.knows[$0] ?? 0 }
        let new = known.filter { $0 == 0 }.count
        let growing = known.filter { $0 > 0 && $0 < 0.8 }.count
        let practised = reel.words.intersection(learner.practising).count
        var score = 3 * known.reduce(0, +) / Double(known.count)          // how much of it makes sense
        score -= 0.2 * Double(max(0, new - newWords.upperBound))          // too much at once
        score -= 0.4 * Double(max(0, newWords.lowerBound - new))          // nothing to learn
        score += 0.15 * Double(min(growing, 5))                           // builds on earlier reels
        score += 0.4 * Double(min(practised, 3))                          // brings back their flashcards
        score += 0.6 * Double(reel.fun)
        score -= 0.5 * max(0, (reel.pace ?? 0) - learner.pace)
        if last.last?.user == reel.user { score -= 0.8 } else if last.suffix(4).contains(where: { $0.user == reel.user }) { score -= 0.3 }
        return score
    }

    /// A reel watched before.
    struct Past {
        var reel: Reel, view: View
        /// The last time, and whether they watched it to the end then.
        var date: Date, finished: Bool
    }

    /// Seen before and worth seeing again: they liked it, didn't skip it last time, and it has rested.
    static let rest: TimeInterval = 2 * 86_400
    /// New reels between two that come back, while there are new ones.
    static let between = 3

    /// The next reel: a new one, or one they liked earlier when that is the better choice. Nil only when there is neither.
    /// `except`: those already on their way or on the phone.
    static func next(from fresh: [Reel], past: [Past], for learner: Learner, after last: [Reel] = [], except taken: Set<String> = [], hook: Bool = false, now: Date = .now) -> String? {
        let new = plan(1, from: fresh, for: learner, after: last, hook: hook).first.flatMap { code in fresh.first { $0.code == code } }
        let seen = Set(past.map(\.reel.code)), nearby = taken.union(last.map(\.code))
        if let new, new.opening != nil || last.suffix(between).contains(where: { seen.contains($0.code) }) { return new.code }
        // With nothing new left, one from today is better than an empty screen.
        let back = past.filter { $0.finished && $0.view.liking > 0 && !nearby.contains($0.reel.code) && (new == nil || now.timeIntervalSince($0.date) >= rest) }
            .map { ($0.reel.code, pull($0.reel, for: learner, after: last, hook: hook) + again($0, now)) }.max { $0.1 < $1.1 }
        guard let new else { return back?.0 }
        guard let back, back.1 > pull(new, for: learner, after: last, hook: hook) else { return new.code }
        return back.0
    }

    /// What having seen it does to its pull: they liked it, but it is no longer new, most of all shortly after.
    private static func again(_ past: Past, _ now: Date) -> Double {
        2 * past.view.liking - 2 - 3 * exp(-now.timeIntervalSince(past.date) / 86_400 / 7)
    }

    /// Words of a reel this learner knew: reviewed, studied, or heard in at least two reels.
    static func known(_ words: Set<String>, by learner: Learner) -> Int { words.filter { learner.knows[$0] ?? 0 >= 0.5 }.count }

    /// Among reels that suit the learner: which one keeps them watching.
    private static func pull(_ reel: Reel, for learner: Learner, after last: [Reel], hook: Bool) -> Double {
        var pull = score(reel, for: learner, after: last)
        if let before = last.last { pull -= 0.3 * Double(min(2, reel.traits.intersection(before.traits).count)) }
        pull += 2 * learner.taste.interest(in: reel)
        if hook { return pull + 0.7 * Double(reel.fun) }
        return pull + 3 * learner.taste.unknown(reel)
    }

    /// `hook`: the first one must win them over, after a few skips. It may break into the opening.
    /// The next reels in order: the opening first, then the best for this learner, each chosen as if those before it had been watched.
    static func plan(_ count: Int, from reels: [Reel], for learner: Learner, after last: [Reel] = [], hook: Bool = false) -> [String] {
        var left = reels, learner = learner, last = last, out: [String] = []
        while out.count < count, !left.isEmpty {
            let opening = hook && out.isEmpty ? nil : left.indices.filter { left[$0].opening != nil }.min { left[$0].opening! < left[$1].opening! }
            let suitable = left.indices.map { ($0, score(left[$0], for: learner, after: last)) }.sorted { $0.1 > $1.1 }.prefix(shortlist).map(\.0)
            let next = left.remove(at: opening ?? suitable.map { ($0, pull(left[$0], for: learner, after: last, hook: hook && out.isEmpty)) }.max { $0.1 < $1.1 }!.0)
            out.append(next.code)
            learner.heard(next.words)
            last.append(next)
        }
        return out
    }
}
