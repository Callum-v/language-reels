#if canImport(UserNotifications)
import Foundation
import UserNotifications
import IncentivesCore

/// Local notification reminders. Local notifications can't check state when they fire,
/// so we reschedule the next 7 days every time something changes.
public enum ReminderScheduler {
    public static let idPrefix = "incentives."
    static let daysAhead = 7
    static let saverHour = 21
    static let saverMinute = 30

    static let phrases = [
        "加油 (jiāyóu): keep going!",
        "你好 (nǐ hǎo)! A few reels are waiting.",
        "一点点 (yì diǎndiǎn): a little bit every day adds up.",
        "慢慢来 (màn man lái): take it slow, but take it.",
        "学习 (xuéxí) time! Your cards miss you.",
    ]

    @discardableResult
    public static func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    public static func cancelAll() async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let ids = pending.map(\.identifier).filter { $0.hasPrefix(idPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }

    public static func reschedule(settings: ReminderSettings, engine: IncentivesEngine, upNext: String? = nil, now: Date = Date()) async {
        await cancelAll()
        guard settings.enabled else { return }
        let center = UNUserNotificationCenter.current()
        let status = await center.notificationSettings().authorizationStatus
        guard status != .denied && status != .notDetermined else { return }

        let cal = engine.calendar
        let streak = engine.state.streak.current
        let activeToday = engine.isStreakActiveToday(now: now)

        var upNext = upNext
        for offset in 0..<daysAhead {
            guard let dayDate = cal.date(byAdding: .day, value: offset, to: now) else { continue }
            var comps = cal.dateComponents([.year, .month, .day], from: dayDate)
            comps.hour = settings.hour
            comps.minute = settings.minute
            if offset == 0 {
                if activeToday { continue }
                if let fire = cal.date(from: comps), fire <= now { continue }
            }
            let content = UNMutableNotificationContent()
            // Streak shown for tomorrow onward assumes it survives today; keep wording soft.
            let expectedStreak = offset == 0 ? streak : (activeToday && offset == 1 ? streak : 0)
            if expectedStreak > 0 {
                content.title = "Keep your \(expectedStreak)-day 🔥 streak going"
                content.body = "A couple of reels or reviews is all it takes today."
            } else {
                content.title = "Time for some Chinese"
                content.body = phrases[(offset + streak) % phrases.count]
            }
            if let line = upNext { content.body = "Up next: \(line)"; upNext = nil }   // once: the same line every day would wear out
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: "\(idPrefix)daily.\(offset)", content: content, trigger: trigger))
        }

        if settings.streakSaver && engine.isStreakAtRisk(now: now) {
            var comps = cal.dateComponents([.year, .month, .day], from: now)
            comps.hour = saverHour
            comps.minute = saverMinute
            if let fire = cal.date(from: comps), fire > now {
                let content = UNMutableNotificationContent()
                content.title = "Your \(streak)-day streak ends at midnight 🔥"
                let need = engine.xpNeededForStreakToday(now: now)
                content.body = "Earn \(need) more XP to save it. One reel will do."
                content.sound = .default
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                try? await center.add(UNNotificationRequest(identifier: "\(idPrefix)saver", content: content, trigger: trigger))
            }
        }
    }
}
#endif
