import Foundation

/// FSRS-5 scheduler (port of open-spaced-repetition/py-fsrs 5.x, without fuzz).
struct FSRS {
    static let defaultWeights: [Double] = [
        0.40255, 1.18385, 3.173, 15.69105, 7.1949, 0.5345, 1.4604, 0.0046,
        1.54575, 0.1192, 1.01925, 1.9395, 0.11, 0.29605, 2.2698, 0.2315,
        2.9898, 0.51655, 0.6621,
    ]
    static let decay: Double = -0.5
    static let factor: Double = pow(0.9, 1 / decay) - 1   // = 19/81

    var w: [Double] = FSRS.defaultWeights
    var requestRetention: Double = 0.9
    var maximumIntervalDays: Int = 365
    var learningSteps: [TimeInterval] = [60, 600]          // 1m, 10m
    var relearningSteps: [TimeInterval] = [600]            // 10m

    // MARK: - Public

    /// Returns the card after being reviewed with `rating` at `now`.
    func next(_ card: Card, rating: Rating, now: Date) -> Card {
        var c = card
        let elapsedDays: Int? = c.lastReview.map { Self.wholeDays(from: $0, to: now) }
        let r = Double(rating.rawValue)

        // 1. Update memory state (stability / difficulty).
        if c.state == .new || c.stability <= 0 {
            c.stability = initialStability(rating)
            c.difficulty = initialDifficulty(r)
            if c.state == .new { c.state = .learning; c.step = 0 }
        } else if let e = elapsedDays, e < 1 {
            c.stability = shortTermStability(c.stability, r)
            c.difficulty = nextDifficulty(c.difficulty, r)
        } else {
            let ret = retrievability(elapsedDays: Double(elapsedDays ?? 0), stability: c.stability)
            c.stability = nextStability(d: c.difficulty, s: c.stability, r: ret, rating: rating)
            c.difficulty = nextDifficulty(c.difficulty, r)
        }

        c.stability = max(c.stability, 0.01)

        // 2. Work out the next interval and state.
        let interval: TimeInterval
        switch c.state {
        case .new, .learning:
            interval = stepInterval(&c, rating: rating, steps: learningSteps)
        case .relearning:
            interval = stepInterval(&c, rating: rating, steps: relearningSteps)
        case .review:
            if rating == .again {
                c.lapses += 1
                if relearningSteps.isEmpty {
                    interval = days(nextIntervalDays(c.stability))
                } else {
                    c.state = .relearning
                    c.step = 0
                    interval = relearningSteps[0]
                }
            } else {
                interval = days(nextIntervalDays(c.stability))
            }
        }

        c.reps += 1
        c.due = now.addingTimeInterval(interval)
        c.lastReview = now
        return c
    }

    /// Probability of recall after `elapsedDays` for a memory of `stability` days.
    func retrievability(elapsedDays: Double, stability: Double) -> Double {
        guard stability > 0 else { return 0 }
        return pow(1 + Self.factor * max(0, elapsedDays) / stability, Self.decay)
    }

    func nextIntervalDays(_ stability: Double) -> Int {
        let raw = (stability / Self.factor) * (pow(requestRetention, 1 / Self.decay) - 1)
        return min(max(Int(raw.rounded()), 1), maximumIntervalDays)
    }

    // MARK: - Steps

    private func stepInterval(_ c: inout Card, rating: Rating, steps: [TimeInterval]) -> TimeInterval {
        if steps.isEmpty || (c.step >= steps.count && rating != .again) {
            return graduate(&c)
        }
        switch rating {
        case .again:
            c.step = 0
            return steps[0]
        case .hard:
            if c.step == 0 {
                return steps.count >= 2 ? (steps[0] + steps[1]) / 2 : steps[0] * 1.5
            }
            return steps[min(c.step, steps.count - 1)]
        case .good:
            if c.step + 1 >= steps.count { return graduate(&c) }
            c.step += 1
            return steps[c.step]
        case .easy:
            return graduate(&c)
        }
    }

    private func graduate(_ c: inout Card) -> TimeInterval {
        c.state = .review
        c.step = 0
        return days(nextIntervalDays(c.stability))
    }

    // MARK: - FSRS-5 formulas

    private func initialStability(_ rating: Rating) -> Double {
        max(w[rating.rawValue - 1], 0.1)
    }

    private func initialDifficulty(_ r: Double) -> Double {
        clampD(w[4] - exp(w[5] * (r - 1)) + 1)
    }

    private func nextDifficulty(_ d: Double, _ r: Double) -> Double {
        let delta = -(w[6] * (r - 3))
        let damped = d + (10 - d) * delta / 9
        let reverted = w[7] * initialDifficulty(4) + (1 - w[7]) * damped
        return clampD(reverted)
    }

    private func shortTermStability(_ s: Double, _ r: Double) -> Double {
        s * exp(w[17] * (r - 3 + w[18]))
    }

    private func nextStability(d: Double, s: Double, r: Double, rating: Rating) -> Double {
        if rating == .again {
            let longTerm = w[11] * pow(d, -w[12]) * (pow(s + 1, w[13]) - 1) * exp((1 - r) * w[14])
            let shortTerm = s / exp(w[17] * w[18])
            return min(longTerm, shortTerm)
        }
        let hardPenalty = rating == .hard ? w[15] : 1
        let easyBonus = rating == .easy ? w[16] : 1
        return s * (1 + exp(w[8]) * (11 - d) * pow(s, -w[9]) * (exp((1 - r) * w[10]) - 1) * hardPenalty * easyBonus)
    }

    private func clampD(_ d: Double) -> Double { min(max(d, 1), 10) }
    private func days(_ n: Int) -> TimeInterval { TimeInterval(n) * 86_400 }

    static func wholeDays(from a: Date, to b: Date) -> Int {
        Int((b.timeIntervalSince(a) / 86_400).rounded(.down))
    }
}
