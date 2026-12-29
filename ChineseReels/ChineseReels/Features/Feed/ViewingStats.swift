import Foundation

/// How much the reels hold this one person, from what `FeedHistory` saves on the phone. Nothing leaves it.
struct ViewingStats: Equatable {
    static let file = "reels-watched.json"
    /// What this needs of a saved watch.
    struct Watch: Decodable { var seconds: Double, length: Double, date: Date }

    var visits = 0, reels = 0, minutes = 0.0, skipped = 0
    /// Days with reels that are over by one day, and how many of them were followed by another.
    var days = 0, cameBack = 0

    /// Half an hour without a reel ends a visit.
    init(_ watches: [Watch], now: Date = .now, calendar: Calendar = .current) {
        var last = Date.distantPast, active: Set<Date> = []
        for watch in watches.sorted(by: { $0.date < $1.date }) {
            if watch.date.timeIntervalSince(last) > 1800 { visits += 1 }
            last = watch.date
            reels += 1
            minutes += watch.seconds / 60
            if ReelPicker.View(traits: [], seconds: watch.seconds, length: watch.length).skipped { skipped += 1 }
            active.insert(calendar.startOfDay(for: watch.date))
        }
        for day in active {
            guard let next = calendar.date(byAdding: .day, value: 1, to: day), next < calendar.startOfDay(for: now) || active.contains(next) else { continue }
            days += 1
            if active.contains(next) { cameBack += 1 }
        }
    }
}
