import Foundation
import Observation
import IncentivesCore

/// A major reward waiting to be shown as a full celebration card.
public struct Celebration: Identifiable, Equatable {
    public let id = UUID()
    public let reward: Reward
    public init(reward: Reward) { self.reward = reward }
}

/// A small "+N XP" toast. Several rewards from one event are summed into one toast.
public struct XPGain: Identifiable, Equatable {
    public let id = UUID()
    public let amount: Int
    /// Set when this event extended the streak.
    public let streakDays: Int?
    public init(amount: Int, streakDays: Int? = nil) { self.amount = amount; self.streakDays = streakDays }
}

/// The app-facing incentives object. Create one in the App, inject with `.environment(store)`.
/// Persists itself to a JSON file after every change.
@MainActor
@Observable
public final class IncentivesStore {
    public private(set) var engine: IncentivesEngine
    public private(set) var celebrations: [Celebration] = []
    public private(set) var lastXPGain: XPGain?

    @ObservationIgnored private let fileURL: URL?
    @ObservationIgnored public var clock: () -> Date
    /// The reel that plays next, in a few words, for the next reminder.
    @ObservationIgnored public var upNext: String? { didSet { if upNext != oldValue { rescheduleReminders() } } }
    @ObservationIgnored private var reminderTask: Task<Void, Never>?

    nonisolated public static var defaultFileURL: URL { URL.documentsDirectory.appending(path: "incentives.json") }

    /// - Parameter fileURL: where to save; `nil` keeps everything in memory (previews, tests).
    public init(fileURL: URL? = IncentivesStore.defaultFileURL,
                config: IncentivesConfig = .standard,
                calendar: Calendar = .current,
                clock: @escaping () -> Date = { Date() }) {
        self.fileURL = fileURL
        self.clock = clock
        var state = IncentivesState()
        if let fileURL, let data = try? Data(contentsOf: fileURL) {
            let d = JSONDecoder()
            d.dateDecodingStrategy = .iso8601
            if let loaded = try? d.decode(IncentivesState.self, from: data) {
                state = loaded
            } else {
                // Never overwrite a file we couldn't read: keep it next to the new one.
                let stamp = Int(Date().timeIntervalSince1970)
                let aside = fileURL.deletingLastPathComponent()
                    .appending(path: fileURL.lastPathComponent + ".corrupt-\(stamp)")
                try? FileManager.default.moveItem(at: fileURL, to: aside)
            }
        }
        self.engine = IncentivesEngine(state: state, config: config, calendar: calendar)
        let rewards = engine.reconcile(now: clock())
        handle(rewards)
    }

    // MARK: Convenience reads

    public var state: IncentivesState { engine.state }
    public var config: IncentivesConfig { engine.config }
    public var now: Date { clock() }

    // MARK: Inputs

    public func record(_ event: IncentiveEvent) {
        handle(engine.record(event, now: clock()))
    }

    public func syncDeck(_ words: [DeckWordSummary]) {
        handle(engine.syncDeck(words, now: clock()))
    }

    public func setDailyGoal(xp: Int) {
        handle(engine.setDailyGoal(xp: xp, now: clock()))
    }

    /// Wipes XP, streaks, achievements and stats. Keeps the daily goal and reminder settings.
    public func resetProgress() {
        var fresh = IncentivesState()
        fresh.dailyGoalXP = engine.state.dailyGoalXP
        fresh.reminder = engine.state.reminder
        engine.state = fresh
        celebrations = []
        lastXPGain = nil
        handle([])
    }

    /// Call when the app becomes active (scenePhase == .active).
    public func refresh() {
        handle(engine.reconcile(now: clock()))
    }

    public func updateReminders(_ settings: ReminderSettings) {
        engine.state.reminder = settings
        handle([])
    }

    public func dismissCelebration(_ c: Celebration) {
        celebrations.removeAll { $0.id == c.id }
    }

    public func clearXPGain(_ id: UUID) {
        if lastXPGain?.id == id { lastXPGain = nil }
    }

    // MARK: Internals

    private func handle(_ rewards: [Reward]) {
        var xp = 0
        var streak: Int?
        for r in rewards {
            switch r {
            case let .xp(n, _): xp += n
            case let .streakExtended(days): streak = days
            default: celebrations.append(Celebration(reward: r))
            }
        }
        if xp > 0 || streak != nil { lastXPGain = XPGain(amount: xp, streakDays: streak) }
        save()
        rescheduleReminders()
    }

    private func save() {
        guard let fileURL else { return }
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.sortedKeys]
        guard let data = try? e.encode(engine.state) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    private func rescheduleReminders() {
        #if canImport(UserNotifications)
        guard fileURL != nil else { return } // no notifications from previews / in-memory stores
        // Debounced and serialized: a newer call cancels the pending one, so overlapping
        // reschedules can't interleave.
        let engine = self.engine
        let now = clock(), upNext = upNext
        let previous = reminderTask
        previous?.cancel()
        reminderTask = Task {
            _ = await previous?.value
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            await ReminderScheduler.reschedule(settings: engine.state.reminder, engine: engine, upNext: upNext, now: now)
        }
        #endif
    }
}

extension IncentivesStore {
    /// An in-memory store with a few days of sample activity, for SwiftUI previews.
    public static func preview() -> IncentivesStore {
        let cal = Calendar.current
        let today = Date()
        var engine = IncentivesEngine()
        for back in stride(from: 9, through: 1, by: -1) {
            let d = cal.date(byAdding: .day, value: -back, to: today)!
            engine.record(.clipFinished(clipID: "clip-\(back)"), now: d)
            for i in 0..<(back % 4 + 3) {
                engine.record(.cardReviewed(hanzi: "字\(i)", rating: 3, wasNew: i == 0), now: d)
            }
            engine.record(.wordAdded(hanzi: "词\(back)"), now: d)
        }
        engine.record(.cardReviewed(hanzi: "你好", rating: 4, wasNew: false), now: today)
        let words = (0..<60).map { DeckWordSummary(hanzi: "w\($0)", hsk: $0 % 3 + 1, isMature: $0 < 23) }
        engine.syncDeck(words, now: today)
        let store = IncentivesStore(fileURL: nil)
        store.engine = engine
        store.celebrations = []
        return store
    }
}
