import Foundation

/// One stretch of the manual timer.
public struct Session: Codable, Equatable, Sendable {
    public var start: Date
    public var end: Date
    public var label: String

    public init(start: Date, end: Date, label: String) {
        self.start = start
        self.end = end
        self.label = label
    }
}

public enum TimerState: Codable, Equatable, Sendable {
    case stopped
    case running(since: Date, lastActive: Date, label: String)
    case paused(label: String)
}

/// Everything the app remembers: the manual timer, added time and sent reminders.
public struct Timebook: Codable, Equatable, Sendable {
    public private(set) var sessions: [Session] = []
    public private(set) var state: TimerState = .stopped
    /// Minutes added by hand, by day key.
    public private(set) var addedMinutes: [String: Double] = [:]
    private var reminderDay = ""
    private var sentReminders: [Int] = []
    // Optional, so that files written by 0.1.0 still load.
    private var alertDay: String?
    private var alertedProjects: [String]?

    public init() {}

    public var isRunning: Bool {
        if case .running = state { return true }
        return false
    }

    // MARK: Timer

    /// Starts, or resumes after a pause.
    public mutating func start(label: String, at now: Date) {
        guard !isRunning else { return }
        state = .running(since: now, lastActive: now, label: label)
    }

    public mutating func pause(at now: Date) {
        checkActivity(now: now, idleSeconds: 0)  // the click itself is activity; catches a sleep before it
        guard case let .running(since, _, label) = state else { return }
        close(from: since, to: now, label: label)
        state = .paused(label: label)
    }

    public mutating func stop(at now: Date) {
        pause(at: now)
        state = .stopped
    }

    public mutating func rename(_ label: String) {
        switch state {
        case .stopped: break
        case let .running(since, lastActive, _): state = .running(since: since, lastActive: lastActive, label: label)
        case .paused: state = .paused(label: label)
        }
    }

    /// Auto-pause: more than `gapMinutes` without keyboard or mouse (idle, sleep or app not running)
    /// ends the running session at the last activity. Returns true if it paused.
    @discardableResult
    public mutating func checkActivity(
        now: Date,
        idleSeconds: TimeInterval,
        gapMinutes: Int = TimeCounting.defaultGapMinutes
    ) -> Bool {
        guard case let .running(since, lastActive, label) = state else { return false }
        let gap = TimeInterval(gapMinutes * 60)
        let seen = max(lastActive, now.addingTimeInterval(-idleSeconds))
        let end: Date
        if seen.timeIntervalSince(lastActive) > gap {
            end = lastActive  // came back after a long absence
        } else if now.timeIntervalSince(seen) > gap {
            end = seen  // still away
        } else {
            state = .running(since: since, lastActive: seen, label: label)
            return false
        }
        close(from: since, to: end, label: label)
        state = .paused(label: label)
        return true
    }

    private mutating func close(from start: Date, to end: Date, label: String) {
        guard end > start else { return }
        sessions.append(Session(start: start, end: end, label: label))
    }

    // MARK: Totals

    public mutating func add(minutes: Double, at now: Date, clock: DayClock) {
        let key = clock.key(for: now)
        addedMinutes[key] = max(0, addedMinutes[key, default: 0] + minutes)
    }

    /// Sessions of the day that contains `date`, cut at the day's edges, the running one included.
    public func blocks(on date: Date, now: Date, clock: DayClock) -> [Session] {
        var all = sessions
        if case let .running(since, _, label) = state, now > since {
            all.append(Session(start: since, end: now, label: label))
        }
        let day = clock.interval(containing: date)
        return all.compactMap { session in
            let start = max(session.start, day.start)
            let end = min(session.end, day.end)
            return end > start ? Session(start: start, end: end, label: session.label) : nil
        }
    }

    /// Timer and log time of one day (an overlap counts once) plus added time.
    public func usedMinutes(on date: Date, now: Date, clock: DayClock, logEvents: [Date] = []) -> Double {
        let timer = blocks(on: date, now: now, clock: clock)
            .map { DateInterval(start: $0.start, end: $0.end) }
        let logs = Self.logBlocks(logEvents, on: date, now: now, clock: clock)
        return TimeCounting.minutes(of: TimeCounting.union(timer + logs))
            + addedMinutes[clock.key(for: date), default: 0]
    }

    /// Drops the log timestamps that do not change any block, so totals stay cheap to compute.
    public static func thinned(_ events: [Date], clock: DayClock) -> [Date] {
        let sorted = events.sorted()
        guard var kept = sorted.first else { return [] }
        let gap = TimeInterval(TimeCounting.defaultGapMinutes * 60)
        var day = clock.interval(containing: kept)
        var result = [kept]
        for index in sorted.indices.dropFirst() {
            let event = sorted[index]
            if event >= day.end {  // the first of a day is always needed
                day = clock.interval(containing: event)
                result.append(event)
                kept = event
                continue
            }
            let next = index + 1 < sorted.endIndex ? sorted[index + 1] : nil
            // Needed: the last of a day, or without it the next one would look like a new block.
            if let next, next < day.end, next.timeIntervalSince(kept) <= gap { continue }
            result.append(event)
            kept = event
        }
        return result
    }

    /// Blocks of work from log timestamps, for the day that contains `date`.
    public static func logBlocks(_ events: [Date], on date: Date, now: Date, clock: DayClock) -> [DateInterval] {
        let day = clock.interval(containing: date)
        let ofDay = events.filter { $0 >= day.start && $0 < day.end }
        return TimeCounting.blocks(events: ofDay, now: now).compactMap { block in
            let end = min(block.end, day.end)
            return end > block.start ? DateInterval(start: block.start, end: end) : nil
        }
    }

    // MARK: Reminders

    /// Projects that just used up their budget, once a day each. Marks them as told.
    public mutating func takeProjectAlerts(_ overBudget: [String], now: Date, clock: DayClock) -> [String] {
        let today = clock.key(for: now)
        var told = alertDay == today ? alertedProjects ?? [] : []
        let new = overBudget.filter { !told.contains($0) }
        guard !new.isEmpty else { return [] }
        told += new
        alertDay = today
        alertedProjects = told
        return new
    }

    /// The reminder to show now (threshold in minutes), if any. Marks it as sent.
    public mutating func takeReminder(
        now: Date,
        config: ReminderConfig,
        clock: DayClock,
        logEvents: [Date] = []
    ) -> Int? {
        let today = clock.key(for: now)
        if reminderDay != today {
            reminderDay = today
            sentReminders = []
        }
        let due = Reminders.due(
            usedMinutes: usedMinutes(on: now, now: now, clock: clock, logEvents: logEvents),
            config: config,
            alreadySent: sentReminders)
        sentReminders += due.keys
        return due.top
    }
}
