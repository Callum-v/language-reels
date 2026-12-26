import Foundation

/// FSRS rating buttons.
enum Rating: Int, Codable, CaseIterable {
    case again = 1, hard = 2, good = 3, easy = 4
    var label: String { ["Again", "Hard", "Good", "Easy"][rawValue - 1] }
}

enum CardState: Int, Codable {
    case new = 0, learning = 1, review = 2, relearning = 3
}

/// One flashcard. `id` is the word's hanzi (same word in two clips = one card).
struct Card: Codable, Identifiable, Hashable {
    var id: String { hanzi }
    var hanzi: String
    var pinyin: String
    var english: String
    var exampleZh: String?
    var examplePinyin: String?
    var exampleEn: String?
    var clipID: String?
    var addedAt: Date = .now

    // FSRS memory state
    var state: CardState = .new
    var due: Date = .now
    var stability: Double = 0
    var difficulty: Double = 0
    var reps: Int = 0
    var lapses: Int = 0
    var lastReview: Date?
    /// Learning-step index for learning/relearning cards.
    var step: Int = 0

    /// "Known" = graduated to review with stability >= 21 days.
    var isMature: Bool { state == .review && stability >= 21 }
}

struct ReviewLog: Codable, Hashable {
    var hanzi: String
    var rating: Rating
    var date: Date
    var stateBefore: CardState
}

// Tolerant decoding: a missing or odd field must never make the whole deck fail to load.
extension Card {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func v<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            (try? c.decodeIfPresent(T.self, forKey: key)) ?? fallback
        }
        let hanzi: String = try c.decode(String.self, forKey: .hanzi)
        self.init(hanzi: hanzi, pinyin: v(.pinyin, ""), english: v(.english, ""))
        exampleZh = v(.exampleZh, nil as String?)
        examplePinyin = v(.examplePinyin, nil as String?)
        exampleEn = v(.exampleEn, nil as String?)
        clipID = v(.clipID, nil as String?)
        addedAt = v(.addedAt, Date.now)
        state = v(.state, CardState.new)
        due = v(.due, Date.now)
        stability = v(.stability, 0.0)
        difficulty = v(.difficulty, 0.0)
        reps = v(.reps, 0)
        lapses = v(.lapses, 0)
        lastReview = v(.lastReview, nil as Date?)
        step = v(.step, 0)
    }
}
