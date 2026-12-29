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

    /// What they enjoy, from their views, oldest first. Recent ones count most: half as much after 14 reels.
    struct Taste {
        private var liking: [String: Double] = [:], met: [String: Double] = [:]

        init(_ views: [View] = [], telling: [String: Double] = [:]) {
            for (age, view) in views.reversed().enumerated() {
                for trait in view.traits {
                    let weight = pow(0.95, Double(age)) * (telling[trait] ?? 1)
                    liking[trait, default: 0] += weight * view.liking
                    met[trait, default: 0] += weight
                }
            }
        }

        /// -1 to 1, near 0 while little is known.
        func interest(in reel: Reel) -> Double {
            reel.traits.reduce(0) { $0 + (liking[$1] ?? 0) } / (2 + familiar(reel))
        }
        func familiar(_ reel: Reel) -> Double { reel.traits.reduce(0) { $0 + (met[$1] ?? 0) } }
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
    /// Every so many reels, something unlike what they have seen, to find out whether they like it.
    static let surprise = 6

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
        score += 0.3 * Double(reel.fun)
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

    /// Every so many reels, one they loved may come back. 0 turns this off.
    static let rerun = 8
    static let rest: TimeInterval = 3 * 86_400

    /// The loved reel with the most flashcards to review in it, when it is time for one.
    static func rerun(from past: [Past], for learner: Learner, now: Date = .now) -> String? {
        guard rerun > 0, learner.place % rerun == rerun - 1 else { return nil }
        let due = { (reel: Reel) in reel.words.intersection(learner.practising).count }
        return past.filter { $0.finished && $0.view.liking >= 0.9 && now.timeIntervalSince($0.date) >= rest && due($0.reel) > 0 }
            .max { (due($0.reel), $1.date) < (due($1.reel), $0.date) }?.reel.code
    }

    /// Words of a reel this learner knew: reviewed, studied, or heard in at least two reels.
    static func known(_ words: Set<String>, by learner: Learner) -> Int { words.filter { learner.knows[$0] ?? 0 >= 0.5 }.count }

    /// Among reels that suit the learner: which one keeps them watching.
    private static func pull(_ reel: Reel, for learner: Learner, after last: [Reel], hook: Bool) -> Double {
        var pull = score(reel, for: learner, after: last)
        if let before = last.last { pull -= 0.3 * Double(min(2, reel.traits.intersection(before.traits).count)) }
        if hook { return pull + 0.7 * Double(reel.fun) + 5 * learner.taste.interest(in: reel) }
        if learner.place % surprise == surprise - 1 { return pull - 0.3 * min(5, learner.taste.familiar(reel)) }
        return pull + 3 * learner.taste.interest(in: reel)
    }

    /// `hook`: the first one must win them over, when the app opens or after a few skips.
    /// The next reels in order: the opening first, then the best for this learner, each chosen as if those before it had been watched.
    static func plan(_ count: Int, from reels: [Reel], for learner: Learner, after last: [Reel] = [], hook: Bool = false) -> [String] {
        var left = reels, learner = learner, last = last, out: [String] = []
        while out.count < count, !left.isEmpty {
            let opening = left.indices.filter { left[$0].opening != nil }.min { left[$0].opening! < left[$1].opening! }
            let suitable = left.indices.map { ($0, score(left[$0], for: learner, after: last)) }.sorted { $0.1 > $1.1 }.prefix(shortlist).map(\.0)
            let next = left.remove(at: opening ?? suitable.map { ($0, pull(left[$0], for: learner, after: last, hook: hook && out.isEmpty)) }.max { $0.1 < $1.1 }!.0)
            out.append(next.code)
            learner.heard(next.words)
            last.append(next)
        }
        return out
    }
}
