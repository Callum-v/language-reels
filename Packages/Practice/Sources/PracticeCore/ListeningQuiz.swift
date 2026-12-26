import Foundation

/// "Hear it, pick it" quiz over the user's saved words.
public struct ListeningQuiz: Sendable {
    public enum Answering: String, Codable, Sendable, CaseIterable {
        /// Choices are English meanings.
        case meaning
        /// Choices are hanzi (with pinyin as detail) — harder.
        case hanzi
    }

    public let items: [PracticeItem]
    private let padding: [PracticeItem]

    public init(items: [PracticeItem], padding: [PracticeItem] = StarterWords.items) {
        self.items = items
        self.padding = padding
    }

    /// Whether there are enough distinct words for 4-choice questions.
    public var isPlayable: Bool { !items.isEmpty && Set(items.map(\.hanzi)).union(padding.map(\.hanzi)).count >= 4 }

    /// Build `count` questions (fewer if there are fewer items). Weak/priority items first if given.
    public func questions(count: Int = 10, answering: Answering = .meaning, priority: [String] = [], seed: UInt64 = UInt64.random(in: 0...UInt64.max)) -> [Question] {
        var rng = SeededRNG(seed: seed)
        let unique = Dictionary(items.map { ($0.hanzi, $0) }, uniquingKeysWith: { a, _ in a }).values.sorted { $0.hanzi < $1.hanzi }
        let pri = unique.filter { priority.contains($0.hanzi) }
        let rest = Distractors.shuffled(unique.filter { !priority.contains($0.hanzi) }, rng: &rng)
        let targets = Array((Distractors.shuffled(pri, rng: &rng) + rest).prefix(count))
        let pool = unique + padding
        return targets.enumerated().map { i, item in
            let wrong = Distractors.pick(for: item, from: pool, count: 3, rng: &rng)
            let options = Distractors.shuffled([item] + wrong, rng: &rng)
            let choices = options.map { o -> Choice in
                switch answering {
                case .meaning: return Choice(id: o.hanzi, label: o.shortEnglish)
                case .hanzi: return Choice(id: o.hanzi, label: o.hanzi, detail: o.pinyin)
                }
            }
            return Question(id: "listen-\(i)-\(item.hanzi)", kind: .listening, prompt: "", hint: nil,
                            audio: item.hanzi, choices: choices, answer: item.hanzi, item: item,
                            reveal: "\(item.hanzi) · \(item.pinyin) · \(item.english)")
        }
    }
}
