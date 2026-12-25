import Foundation

/// Log timestamps, all together and by project.
public struct LogSnapshot: Equatable, Sendable {
    public var all: [Date]
    public var byProject: [String: [Date]]

    public init(all: [Date] = [], byProject: [String: [Date]] = [:]) {
        self.all = all
        self.byProject = byProject
    }

    /// Built from the reader's result; folders that give the same project name are joined.
    public init(folders: [String: [Date]], clock: DayClock, home: String = NSHomeDirectory()) {
        var named: [String: [Date]] = [:]
        for (folder, events) in folders { named[ProjectName.of(logFolder: folder, home: home), default: []] += events }
        all = Timebook.thinned(folders.values.flatMap { $0 }, clock: clock)
        byProject = named.mapValues { Timebook.thinned($0, clock: clock) }
    }
}

/// One stretch of work of one project.
public struct Block: Equatable, Sendable {
    public let start: Date
    public let end: Date
    public let project: String
    public let label: String
    public let automatic: Bool

    public var minutes: Double { end.timeIntervalSince(start) / 60 }
}

public struct DayRecord: Codable, Equatable, Sendable {
    public var total: Double
    /// Minutes by project. Parallel work counts in each project, but only once in `total`.
    public var projects: [String: Double]
}

extension Timebook {
    /// Timer and log blocks of the day that contains `date`, oldest first.
    public func allBlocks(on date: Date, now: Date, clock: DayClock, logs: LogSnapshot) -> [Block] {
        var result = blocks(on: date, now: now, clock: clock).map {
            Block(start: $0.start, end: $0.end, project: ProjectName.of(label: $0.label),
                  label: $0.label, automatic: false)
        }
        for (project, events) in logs.byProject {
            result += Self.logBlocks(events, on: date, now: now, clock: clock).map {
                Block(start: $0.start, end: $0.end, project: project, label: project, automatic: true)
            }
        }
        return result.sorted { ($0.start, $0.project) < ($1.start, $1.project) }
    }

    public func record(on date: Date, now: Date, clock: DayClock, logs: LogSnapshot) -> DayRecord {
        var byName: [String: (name: String, intervals: [DateInterval])] = [:]
        for block in allBlocks(on: date, now: now, clock: clock, logs: logs) {
            // "wickmeter: fix" typed by hand and the "Wickmeter" folder are one project.
            let key = block.project.lowercased()
            var entry = byName[key] ?? (block.project, [])
            if block.automatic { entry.name = block.project }
            entry.intervals.append(DateInterval(start: block.start, end: block.end))
            byName[key] = entry
        }
        var projects: [String: Double] = [:]
        for entry in byName.values {
            let minutes = TimeCounting.minutes(of: TimeCounting.union(entry.intervals))
            if minutes > 0 { projects[entry.name] = minutes }
        }
        return DayRecord(
            total: usedMinutes(on: date, now: now, clock: clock, logEvents: logs.all),
            projects: projects)
    }
}

/// Totals by day, kept after the logs are gone.
public struct History: Codable, Equatable, Sendable {
    public private(set) var days: [String: DayRecord] = [:]

    public init() {}

    /// A recent day is replaced. An older one only grows: its logs may have been deleted since.
    public mutating func set(_ record: DayRecord, for key: String, recent: Bool) {
        if let old = days[key] {
            if recent || record.total > old.total { days[key] = record }
        } else if record.total > 0 {
            days[key] = record
        }
        if days[key]?.total == 0 { days[key] = nil }
    }
}

public struct MonthStats: Equatable, Sendable {
    public struct Project: Equatable, Sendable {
        public let name: String
        public let minutes: Double
    }

    public let total: Double
    public let activeDays: Int
    public let daysOverLimit: Int
    /// Biggest first.
    public let projects: [Project]

    public var averagePerActiveDay: Double { activeDays == 0 ? 0 : total / Double(activeDays) }

    /// `month` is "2026-12".
    public init(month: String, history: History, limitMinutes: Int) {
        let records = history.days.filter { $0.key.hasPrefix(month + "-") }.map(\.value)
        total = records.reduce(0) { $0 + $1.total }
        activeDays = records.filter { $0.total > 0 }.count
        daysOverLimit = records.filter { $0.total > Double(limitMinutes) }.count
        var sums: [String: Double] = [:]
        for record in records {
            for (name, minutes) in record.projects { sums[name, default: 0] += minutes }
        }
        projects = sums.map { Project(name: $0.key, minutes: $0.value) }
            .sorted { ($1.minutes, $0.name) < ($0.minutes, $1.name) }
    }
}
