public struct ReminderConfig: Equatable, Sendable {
    /// The daily budget.
    public var limitMinutes: Int
    public var remindAtMinutes: [Int]
    /// After the limit: remind again every N minutes (0 = never).
    public var overtimeEveryMinutes: Int

    public init(
        limitMinutes: Int = 240,
        remindAtMinutes: [Int] = [60, 120, 180, 210, 240],
        overtimeEveryMinutes: Int = 30
    ) {
        self.limitMinutes = limitMinutes
        self.remindAtMinutes = remindAtMinutes
        self.overtimeEveryMinutes = overtimeEveryMinutes
    }
}

public struct DueReminders: Equatable, Sendable {
    /// The threshold to notify about, or `nil` if nothing is due.
    public let top: Int?
    /// Every threshold to mark as sent, including the skipped ones.
    public let keys: [Int]
}

public enum Reminders {
    /// Which reminders should go out now. `alreadySent` = thresholds (minutes) sent today.
    public static func due(
        usedMinutes used: Double,
        config: ReminderConfig,
        alreadySent: [Int]
    ) -> DueReminders {
        var keys = config.remindAtMinutes.filter { used >= Double($0) && !alreadySent.contains($0) }
        let limit = config.limitMinutes
        let every = config.overtimeEveryMinutes
        if every > 0 && used >= Double(limit + every) {
            let key = limit + Int((used - Double(limit)) / Double(every)) * every
            if !alreadySent.contains(key) {
                keys.append(key)
            }
        }
        return DueReminders(top: keys.max(), keys: keys)
    }
}
