import Foundation

public enum TimeCounting {
    /// A longer pause than this ends a block of work.
    public static let defaultGapMinutes = 30

    /// Minutes of work in `events` (timestamps of ONE day). A block still running at `now` counts up to `now`.
    public static func countedMinutes(
        events: [Date],
        now: Date,
        gapMinutes: Int = defaultGapMinutes
    ) -> Double {
        minutes(of: blocks(events: events, now: now, gapMinutes: gapMinutes))
    }

    /// The blocks of work in `events`, oldest first.
    public static func blocks(
        events: [Date],
        now: Date,
        gapMinutes: Int = defaultGapMinutes
    ) -> [DateInterval] {
        let sorted = events.sorted()
        guard let first = sorted.first else { return [] }

        let gap = TimeInterval(gapMinutes * 60)
        var result: [DateInterval] = []
        var start = first
        var last = first
        for event in sorted.dropFirst() {
            if event.timeIntervalSince(last) > gap {
                result.append(DateInterval(start: start, end: last))
                start = event
            }
            last = event
        }
        let idle = now.timeIntervalSince(last)
        if idle >= 0 && idle <= gap {  // session still warm: count up to now
            last = now
        }
        result.append(DateInterval(start: start, end: last))
        return result
    }

    public static func minutes(of blocks: [DateInterval]) -> Double {
        blocks.reduce(0) { $0 + $1.duration } / 60
    }

    /// Overlapping intervals joined, so time seen by two sources is counted once.
    public static func union(_ intervals: [DateInterval]) -> [DateInterval] {
        var result: [DateInterval] = []
        for next in intervals.sorted(by: { $0.start < $1.start }) {
            if let last = result.last, next.start <= last.end {
                result[result.count - 1] = DateInterval(start: last.start, end: max(last.end, next.end))
            } else {
                result.append(next)
            }
        }
        return result
    }
}
