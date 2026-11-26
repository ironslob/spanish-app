import Foundation
import LearningCore

/// The real clock. Lives in the app target because LearningCore never reads the system clock.
struct SystemClock: LearningClock {
    func now() -> Date { Date() }
}

/// A clock that starts at a fixed instant and advances with elapsed process time (DEBUG test hook).
struct OffsetClock: LearningClock {
    private let start: Date
    private let uptimeAtStart: TimeInterval

    init(start: Date) {
        self.start = start
        self.uptimeAtStart = ProcessInfo.processInfo.systemUptime
    }

    func now() -> Date {
        start.addingTimeInterval(ProcessInfo.processInfo.systemUptime - uptimeAtStart)
    }
}

struct RandomIDs: IDGenerating {
    func newID() -> UUID { UUID() }
}

/// Supplies the calendar used for local-day boundaries, read at each use so a timezone change is honoured.
struct CalendarProvider: Sendable {
    private let make: @Sendable () -> LocalCalendar

    init(_ make: @escaping @Sendable () -> LocalCalendar) { self.make = make }

    func calendar() -> LocalCalendar { make() }

    static let system = CalendarProvider { LocalCalendar(timeZoneIdentifier: TimeZone.current.identifier) }

    static func fixed(_ identifier: String) -> CalendarProvider {
        CalendarProvider { LocalCalendar(timeZoneIdentifier: identifier) }
    }
}
