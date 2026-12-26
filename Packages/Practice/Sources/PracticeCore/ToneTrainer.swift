import Foundation

/// Running tone accuracy and confusion counts. Codable so the app can persist it.
public struct ToneStats: Codable, Hashable, Sendable {
    /// confusion[asked][picked] counts, tones 1...4.
    public private(set) var confusion: [Int: [Int: Int]] = [:]

    public init() {}

    public mutating func record(asked: Tone, picked: Tone) {
        confusion[asked.rawValue, default: [:]][picked.rawValue, default: 0] += 1
    }

    public func attempts(_ t: Tone) -> Int { confusion[t.rawValue]?.values.reduce(0, +) ?? 0 }
    public func correct(_ t: Tone) -> Int { confusion[t.rawValue]?[t.rawValue] ?? 0 }

    /// Accuracy 0...1, nil before any attempt.
    public func accuracy(_ t: Tone) -> Double? {
        let a = attempts(t)
        return a == 0 ? nil : Double(correct(t)) / Double(a)
    }

    public var overallAccuracy: Double? {
        let a = Tone.full.map(attempts).reduce(0, +)
        return a == 0 ? nil : Double(Tone.full.map(correct).reduce(0, +)) / Double(a)
    }

    /// The tone pair most often mixed up (either direction), e.g. (2, 3). Nil with no mistakes.
    public var worstPair: (Tone, Tone)? {
        var best: (Tone, Tone, Int)?
        for a in Tone.full { for b in Tone.full where a.rawValue < b.rawValue {
            let n = (confusion[a.rawValue]?[b.rawValue] ?? 0) + (confusion[b.rawValue]?[a.rawValue] ?? 0)
            if n > 0, n > (best?.2 ?? 0) { best = (a, b, n) }
        } }
        return best.map { ($0.0, $0.1) }
    }

    /// Sampling weight per tone: weaker tones come up more (1.0 ... 3.0).
    public func weight(_ t: Tone) -> Double {
        guard let acc = accuracy(t), attempts(t) >= 3 else { return 1.5 }
        return 1.0 + 2.0 * (1.0 - acc)
    }
}

/// Builds tone questions. Adaptive: tones you miss come up more often, and after a
/// miss the trainer serves a "minimal pair" (same syllable, the tone you confused).
public struct ToneTrainer: Sendable {
    public enum Level: Int, Codable, CaseIterable, Sendable {
        /// Pick 1 of 4 tones.
        case standard = 1
        /// Hear two syllables, pick both tones (asked as two questions in a row; same API).
        case pairs = 2
    }

    public var stats: ToneStats
    public let samples: [ToneSample]
    private var rng: SeededRNG
    private var pendingContrast: (base: String, tone: Tone)?
    private var recentBases: [String] = []

    public init(stats: ToneStats = ToneStats(), samples: [ToneSample] = ToneBank.samples, seed: UInt64 = UInt64.random(in: 0...UInt64.max)) {
        self.stats = stats
        self.samples = samples
        self.rng = SeededRNG(seed: seed)
    }

    /// Next question. Choices are the four tones; `answer` is the tone's raw value as a string.
    public mutating func next() -> Question {
        let sample = pickSample()
        recentBases.append(sample.base)
        if recentBases.count > 6 { recentBases.removeFirst() }
        let syl = sample.syllable
        return Question(
            id: "tone-\(sample.base)\(sample.tone.rawValue)-\(rng.next() % 100_000)",
            kind: .tone,
            prompt: sample.base,
            hint: nil,
            audio: sample.hanzi,
            choices: Tone.full.map { Choice(id: String($0.rawValue), label: Pinyin.applyMark(sample.base, tone: $0), detail: $0.name) },
            answer: String(sample.tone.rawValue),
            item: PracticeItem(hanzi: sample.hanzi, pinyin: syl.marked, english: sample.gloss),
            reveal: "\(syl.marked) · \(sample.hanzi) · \(sample.gloss)"
        )
    }

    /// Grade a pick and update stats. Returns the verdict.
    @discardableResult
    public mutating func answer(_ q: Question, picked choiceID: String) -> Verdict {
        guard let asked = Int(q.answer).flatMap(Tone.init(rawValue:)),
              let picked = Int(choiceID).flatMap(Tone.init(rawValue:)) else { return .wrong }
        stats.record(asked: asked, picked: picked)
        if asked != picked {
            // Next question: same syllable in the tone they picked, so they hear the contrast.
            pendingContrast = (q.prompt, picked)
            return .wrong
        }
        return .correct
    }

    private mutating func pickSample() -> ToneSample {
        if let c = pendingContrast {
            pendingContrast = nil
            if let s = samples.first(where: { $0.base == c.base && $0.tone == c.tone }) { return s }
        }
        // Weighted tone choice.
        let weights = Tone.full.map { stats.weight($0) }
        var roll = Double(rng.next() % 1_000_000) / 1_000_000 * weights.reduce(0, +)
        var tone = Tone.full[0]
        for (t, w) in zip(Tone.full, weights) { if roll < w { tone = t; break }; roll -= w }
        var pool = samples.filter { $0.tone == tone && !recentBases.contains($0.base) }
        if pool.isEmpty { pool = samples.filter { $0.tone == tone } }
        if pool.isEmpty { pool = samples }
        return pool[Int(rng.next() % UInt64(pool.count))]
    }
}
