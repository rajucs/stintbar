import Foundation

public struct Settings: Codable, Equatable, Sendable {
    public enum Theme: String, Codable, CaseIterable, Sendable { case system, light, dark }

    public var limitMinutes = 240
    /// Empty = automatic: 1h, 2h, 3h, 30 minutes before the limit, the limit.
    public var customReminderMinutes: [Int] = []
    public var overtimeEveryMinutes = 30
    public var dayStartHour = 0
    public var theme = Theme.system
    /// `defaultSound`, `noSound` or the name of a macOS system sound.
    public var reminderSound = Settings.defaultSound
    /// Used instead once the limit is reached.
    public var limitSound = Settings.defaultSound

    /// Daily budget in minutes by project name.
    public var projectBudgets: [String: Int] = [:]
    /// The project whose countdown the menu bar shows (empty = the whole day).
    public var pinnedProject = ""

    public static let defaultSound = "Default"
    public static let noSound = "None"
    /// Off until the user turns it on.
    public var trackClaudeCode = false
    /// Only project folders whose name contains this (empty = all).
    public var projectFilter = ""

    public init() {}

    /// A file written by an older version may miss keys: those keep their defaults.
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        func read<T: Decodable>(_ key: CodingKeys, _ value: inout T) throws {
            value = try values.decodeIfPresent(T.self, forKey: key) ?? value
        }
        try read(.limitMinutes, &limitMinutes)
        try read(.customReminderMinutes, &customReminderMinutes)
        try read(.overtimeEveryMinutes, &overtimeEveryMinutes)
        try read(.dayStartHour, &dayStartHour)
        try read(.theme, &theme)
        try read(.reminderSound, &reminderSound)
        try read(.limitSound, &limitSound)
        try read(.projectBudgets, &projectBudgets)
        try read(.pinnedProject, &pinnedProject)
        try read(.trackClaudeCode, &trackClaudeCode)
        try read(.projectFilter, &projectFilter)
    }

    public var reminderMinutes: [Int] {
        if !customReminderMinutes.isEmpty { return customReminderMinutes }
        let automatic = [60, 120, 180, limitMinutes - 30, limitMinutes]
        return Set(automatic.filter { $0 > 0 && $0 <= limitMinutes }).sorted()
    }

    public var reminderConfig: ReminderConfig {
        ReminderConfig(
            limitMinutes: limitMinutes,
            remindAtMinutes: reminderMinutes,
            overtimeEveryMinutes: overtimeEveryMinutes)
    }

    /// "60, 120 180" → [60, 120, 180]; anything that is not a minute of a day is dropped.
    public static func parseReminders(_ text: String) -> [Int] {
        let numbers = text.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        return Set(numbers.filter { $0 > 0 && $0 <= 1440 }).sorted()
    }
}
