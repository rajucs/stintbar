import Foundation

/// Which "day" a moment belongs to. A day starts at `startHour` (default midnight).
public struct DayClock: Sendable {
    public var calendar: Calendar
    public var startHour: Int

    public init(calendar: Calendar = .current, startHour: Int = 0) {
        self.calendar = calendar
        self.startHour = startHour
    }

    public func interval(containing date: Date) -> DateInterval {
        var start = boundary(onDayOf: date)
        if date < start {
            start = boundary(onDayOf: calendar.date(byAdding: .day, value: -1, to: date)!)
        }
        let end = boundary(onDayOf: calendar.date(byAdding: .day, value: 1, to: start)!)
        return DateInterval(start: start, end: end)
    }

    /// "2026-12-24"
    public func key(for date: Date) -> String {
        let day = calendar.dateComponents([.year, .month, .day], from: interval(containing: date).start)
        return String(format: "%04d-%02d-%02d", day.year!, day.month!, day.day!)
    }

    private func boundary(onDayOf date: Date) -> Date {
        calendar.date(bySettingHour: startHour, minute: 0, second: 0, of: date)!
    }
}
