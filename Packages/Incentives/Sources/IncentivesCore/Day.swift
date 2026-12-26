import Foundation

/// A calendar day in the user's local time zone, e.g. "2026-12-20".
/// Stored as a string so the JSON file stays readable and time-zone moves don't shift history.
public struct Day: Hashable, Comparable, Codable, Sendable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year; self.month = month; self.day = day
    }

    public init(_ date: Date, calendar: Calendar = .current) {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year ?? 1970, month: c.month ?? 1, day: c.day ?? 1)
    }

    /// Noon on this day, a safe anchor for calendar arithmetic across DST changes.
    public func date(calendar: Calendar = .current) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? Date(timeIntervalSince1970: 0)
    }

    public func adding(days n: Int, calendar: Calendar = .current) -> Day {
        Day(calendar.date(byAdding: .day, value: n, to: date(calendar: calendar)) ?? date(calendar: calendar), calendar: calendar)
    }

    /// Whole days from `self` to `other` (positive when `other` is later).
    public func days(to other: Day, calendar: Calendar = .current) -> Int {
        let a = calendar.startOfDay(for: date(calendar: calendar))
        let b = calendar.startOfDay(for: other.date(calendar: calendar))
        return calendar.dateComponents([.day], from: a, to: b).day ?? 0
    }

    public var description: String { String(format: "%04d-%02d-%02d", year, month, day) }

    public static func < (l: Day, r: Day) -> Bool {
        (l.year, l.month, l.day) < (r.year, r.month, r.day)
    }

    public init(from decoder: Decoder) throws {
        let s = try decoder.singleValueContainer().decode(String.self)
        let parts = s.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Bad day \(s)"))
        }
        self.init(year: parts[0], month: parts[1], day: parts[2])
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(description)
    }
}
