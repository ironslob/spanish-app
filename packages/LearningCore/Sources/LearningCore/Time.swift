import Foundation

/// Source of the current instant. Injected everywhere LearningCore needs "now".
/// LearningCore never reads the system clock itself.
public protocol LearningClock: Sendable {
    func now() -> Date
}

/// Source of fresh identifiers. Injected so tests are deterministic.
public protocol IDGenerating: Sendable {
    func newID() -> UUID
}

/// A calendar and timezone used only for local-day boundaries (the daily new-word allowance).
/// Review intervals never use it: they are elapsed 24-hour periods.
public struct LocalCalendar: Sendable, Equatable, Codable {
    public let timeZoneIdentifier: String

    /// An unknown identifier falls back to UTC rather than silently using the system timezone.
    public init(timeZoneIdentifier: String) {
        self.timeZoneIdentifier =
            TimeZone(identifier: timeZoneIdentifier) == nil ? "UTC" : timeZoneIdentifier
    }

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: timeZoneIdentifier) ?? TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    /// The local calendar date of `date` as `yyyy-MM-dd`.
    public func dayKey(for date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}
