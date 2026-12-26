import Foundation
import Observation

/// The flashcard deck: cards, review history and FSRS scheduling.
@Observable
@MainActor
final class DeckStore {
    private(set) var cards: [Card] = []
    private(set) var logs: [ReviewLog] = []

    var newPerDay: Int {
        didSet { UserDefaults.standard.set(newPerDay, forKey: Self.newPerDayKey) }
    }

    private let scheduler = FSRS()
    private static let deckFile = "deck.json"
    private static let logsFile = "reviews.json"
    private static let newPerDayKey = "newPerDay"
    private static let everAddedKey = "everAddedWords"
    /// Words that were ever added, so removing and re-adding one doesn't earn XP twice.
    private var everAdded: Set<String> = []

    init() {
        newPerDay = (UserDefaults.standard.object(forKey: Self.newPerDayKey) as? Int) ?? 15
        everAdded = Set(UserDefaults.standard.stringArray(forKey: Self.everAddedKey) ?? [])
        cards = Persistence.load([Card].self, from: Self.deckFile) ?? []
        logs = Persistence.load([ReviewLog].self, from: Self.logsFile) ?? []
    }

    // MARK: - Queries

    func contains(_ hanzi: String) -> Bool {
        cards.contains { $0.hanzi == hanzi }
    }

    /// True if this word has been added before (even if it was later removed).
    func hasEverAdded(_ hanzi: String) -> Bool {
        everAdded.contains(hanzi) || contains(hanzi)
    }

    /// Cards due now plus new cards still available today.
    var dueCount: Int { dueCards().count }

    var knownCount: Int { cards.filter(\.isMature).count }

    var newCount: Int { cards.filter { $0.state == .new }.count }

    /// New cards the user may still start today.
    func newAvailableToday(now: Date = .now) -> Int {
        let cal = Calendar.current
        let startedToday = logs.filter { $0.stateBefore == .new && cal.isDate($0.date, inSameDayAs: now) }.count
        return max(0, newPerDay - startedToday)
    }

    /// Learning/relearning first, then review, then new (capped per day).
    func dueCards(now: Date = .now) -> [Card] {
        let learning = cards
            .filter { ($0.state == .learning || $0.state == .relearning) && $0.due <= now }
            .sorted { $0.due < $1.due }
        let review = cards
            .filter { $0.state == .review && $0.due <= now }
            .sorted { $0.due < $1.due }
        let new = cards
            .filter { $0.state == .new }
            .sorted { $0.addedAt < $1.addedAt }
            .prefix(newAvailableToday(now: now))
        return learning + review + Array(new)
    }

    func reviewsOn(day: Date) -> Int {
        let cal = Calendar.current
        return logs.filter { cal.isDate($0.date, inSameDayAs: day) }.count
    }

    /// Human-readable interval the card would get with `rating`, e.g. "1m", "10m", "3d", "2mo".
    func intervalText(for card: Card, rating: Rating, now: Date = .now) -> String {
        let next = scheduler.next(card, rating: rating, now: now)
        return Self.format(next.due.timeIntervalSince(now))
    }

    static func format(_ seconds: TimeInterval) -> String {
        let minutes = seconds / 60
        if minutes < 60 { return "\(max(1, Int(minutes.rounded())))m" }
        let hours = minutes / 60
        if hours < 24 { return "\(Int(hours.rounded()))h" }
        let days = hours / 24
        if days < 30 { return "\(Int(days.rounded()))d" }
        if days < 365 {
            let months = days / 30
            return months < 10 ? String(format: "%.1fmo", months).replacingOccurrences(of: ".0mo", with: "mo") : "\(Int(months.rounded()))mo"
        }
        let years = days / 365
        return String(format: "%.1fy", years).replacingOccurrences(of: ".0y", with: "y")
    }

    // MARK: - Mutations

    @discardableResult
    func add(word: Word, segment: Segment?, clip: Clip?) -> Bool {
        let hanzi = word.hanzi.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !word.isPunctuation, !hanzi.isEmpty, !contains(hanzi) else { return false }
        let entry = word.dictEntry
        let gloss = (word.english?.isEmpty == false) ? word.english! : (entry?.gloss ?? "")
        let pinyin = (word.pinyin?.isEmpty == false) ? word.pinyin! : (entry?.pinyin ?? "")
        let card = Card(
            hanzi: hanzi,
            pinyin: pinyin,
            english: gloss,
            exampleZh: segment?.text,
            examplePinyin: segment?.pinyin,
            exampleEn: segment?.english,
            clipID: clip?.id
        )
        cards.append(card)
        everAdded.insert(hanzi)
        UserDefaults.standard.set(Array(everAdded), forKey: Self.everAddedKey)
        saveCards()
        return true
    }

    func remove(_ hanzi: String) {
        cards.removeAll { $0.hanzi == hanzi }
        saveCards()
    }

    func review(_ hanzi: String, rating: Rating, now: Date = .now) {
        guard let i = cards.firstIndex(where: { $0.hanzi == hanzi }) else { return }
        let before = cards[i]
        cards[i] = scheduler.next(before, rating: rating, now: now)
        logs.append(ReviewLog(hanzi: hanzi, rating: rating, date: now, stateBefore: before.state))
        saveCards()
        Persistence.save(logs, to: Self.logsFile)
    }

    private func saveCards() {
        Persistence.save(cards, to: Self.deckFile)
    }
}
