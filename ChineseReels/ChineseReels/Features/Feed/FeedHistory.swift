import Foundation

extension ReelPicker.Reel {
    /// The bundled clips are generated, so nobody has judged how fun they are, and their speed is much the same.
    init(_ clip: Clip) {
        let user = clip.source?.name ?? ""
        self.init(code: clip.id, user: user, words: Set(clip.segments.flatMap(\.words).filter { !$0.isPunctuation }.map(\.hanzi)),
                  pace: nil, fun: 1, opening: nil, traits: ReelPicker.traits(user: user, seconds: clip.duration, about: clip.title))
    }
}

extension ReelPicker.Flashcard {
    init(_ card: Card) {
        let strength = switch card.state {
        case .new: 0.2
        case .learning, .relearning: 0.35
        case .review: card.isMature ? 1 : 0.8
        }
        self.init(word: card.hanzi, strength: strength, practising: card.state != .review || card.due <= .now)
    }
}

/// What the learner has watched, and with `ReelPicker` what to show next. No screens in here, so tools/reel-order-check can run it on the Mac.
final class FeedHistory {
    /// One reel that was on screen, and the words said in it.
    private struct Watch: Codable {
        let clipID: String, words: Set<String>
        /// Watched, and the reel's own length.
        let seconds: Double, length: Double
        let date: Date
        var finished: Bool { length > 0 && seconds >= length * 0.6 }
    }

    /// Words ticked off in Study, and the deck. Set by the feed.
    var studied: Set<String> = []
    var cards: [Card] = []

    private let file: String?
    private let started = Date.now
    private lazy var watches = file.flatMap { Persistence.load([Watch].self, from: $0) } ?? []
    /// How often each clip came by since the app opened, also when it was passed at once.
    private var passed: [String: Int] = [:]
    /// Skipped one after the other, just now.
    private var skips = 0

    /// `file`: where it is kept, in the app's documents. Nil keeps it in memory only.
    init(file: String? = "reels-watched.json") { self.file = file }

    /// `swiped`: they went on to another reel, so a short look means it didn't appeal.
    func record(_ clip: Clip, seconds: Double, length: Double, swiped: Bool) {
        if swiped { passed[clip.id, default: 0] += 1 }
        // One seen today may be passed quickly on the way back to another.
        let today = watches.contains { $0.clipID == clip.id && $0.date.timeIntervalSinceNow > -86_400 }
        guard length > 0, seconds >= 1 || swiped && !today else { return }
        watches.append(.init(clipID: clip.id, words: ReelPicker.Reel(clip).words, seconds: seconds, length: length, date: .now))
        watches = watches.suffix(2000)
        if swiped { skips = ReelPicker.View(traits: [], seconds: seconds, length: length).skipped ? skips + 1 : 0 }
        if let file { Persistence.save(watches, to: file) }
    }

    /// The next `count` reels. `waiting`: the one on screen and any after it that are already fixed. `before`: those just before them.
    /// Every clip comes round once before any comes round again, except a loved one that has flashcards to review.
    func next(_ count: Int, from clips: [Clip], after waiting: [Clip] = [], before: [Clip] = []) -> [Clip] {
        guard !clips.isEmpty else { return [] }
        let reels = reels(clips)
        let byID = Dictionary(clips.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var learner = learner(clips, reels)
        for clip in waiting { learner.heard(ReelPicker.Reel(clip).words) }

        var shown = passed
        // An older quick look doesn't count, so the reel isn't lost to it.
        for watch in watches where watch.seconds >= 1 && watch.date < started { shown[watch.clipID, default: 0] += 1 }
        for clip in waiting { shown[clip.id, default: 0] += 1 }

        var last = before + waiting, out: [Clip] = []
        func add(_ id: String) {
            guard let clip = byID[id] else { return }
            out.append(clip)
            last.append(clip)
            shown[id, default: 0] += 1
            learner.heard(reels[id]!.words)
        }
        let past = past(reels).filter { old in !last.contains { $0.id == old.reel.code } }
        if let loved = ReelPicker.rerun(from: past, for: learner) { add(loved) }
        while out.count < count {
            let recent = Set(last.suffix(min(5, clips.count - 1)).map(\.id))
            let open = reels.keys.filter { !recent.contains($0) }.sorted()
            let least = open.map { shown[$0] ?? 0 }.min() ?? 0
            let pool = open.filter { shown[$0] ?? 0 == least }.compactMap { reels[$0] }
            let hook = out.isEmpty && (waiting.isEmpty || skips >= 2)
            guard let id = ReelPicker.plan(1, from: pool, for: learner, after: last.suffix(4).map { ReelPicker.Reel($0) }, hook: hook).first else { break }
            add(id)
        }
        return out
    }

    /// Words of this clip that the learner knows now, of all the words in it.
    func known(in clip: Clip, of clips: [Clip]) -> (known: Int, all: Int) {
        let words = ReelPicker.Reel(clip).words
        return (ReelPicker.known(words, by: learner(clips, reels(clips))), words.count)
    }

    private func reels(_ clips: [Clip]) -> [String: ReelPicker.Reel] {
        Dictionary(clips.map { ($0.id, ReelPicker.Reel($0)) }, uniquingKeysWith: { a, _ in a })
    }

    /// The learner's own answer at the start counts too. "A few words" is too little to count on any, the next answers mean HSK 1 and 2.
    private func learner(_ clips: [Clip], _ reels: [String: ReelPicker.Reel]) -> ReelPicker.Learner {
        let level = ReelLevel.saved.rawValue - 1
        let before = level < 1 ? [] : Set(clips.flatMap(\.segments).flatMap(\.words).filter { $0.hsk ?? 9 <= level }.map(\.hanzi))
        var learner = ReelPicker.Learner(before: before.union(studied), heard: watches.filter(\.finished).map(\.words), cards: cards.map { .init($0) },
                                         views: past(reels).map(\.view), telling: ReelPicker.telling(reels.values.map(\.traits)))
        learner.place = watches.count
        return learner
    }

    /// Each reel once, at its latest showing, with all the time spent on it. Oldest first.
    private func past(_ reels: [String: ReelPicker.Reel]) -> [ReelPicker.Past] {
        var seconds: [String: Double] = [:]
        for watch in watches { seconds[watch.clipID, default: 0] += watch.seconds }
        let saved = Set(cards.compactMap(\.clipID))
        var out: [ReelPicker.Past] = []
        for watch in watches.reversed() {
            guard let all = seconds.removeValue(forKey: watch.clipID), let reel = reels[watch.clipID] else { continue }
            out.append(.init(reel: reel, view: .init(traits: reel.traits, seconds: all, length: watch.length, saved: saved.contains(watch.clipID)),
                             date: watch.date, finished: watch.finished))
        }
        return out.reversed()
    }
}
