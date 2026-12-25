import Foundation
import XCTest
@testable import WickmeterCore

final class TrackingTests: XCTestCase {
    private var clock: DayClock {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Dhaka")!
        return DayClock(calendar: calendar)
    }

    private func at(_ hour: Int, _ minute: Int = 0, day: Int = 24) -> Date {
        clock.calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    func testTimerAndLogOverlapCountsOnce() {
        var book = Timebook()
        book.start(label: "", at: at(9))
        book.checkActivity(now: at(9, 20), idleSeconds: 0)
        book.stop(at: at(9, 20))
        let logs = [at(9, 10), at(9, 30)]
        XCTAssertEqual(book.usedMinutes(on: at(12), now: at(12), clock: clock, logEvents: logs), 30)
    }

    func testLogEventsOfAnotherDayAreNotCounted() {
        let logs = [at(23, 50), at(0, 5, day: 25), at(0, 10, day: 25)]
        let book = Timebook()
        XCTAssertEqual(book.usedMinutes(on: at(12, day: 25), now: at(12, day: 25), clock: clock, logEvents: logs), 5)
    }

    func testWarmBlockOfYesterdayStopsAtMidnight() {
        let blocks = Timebook.logBlocks([at(23, 50)], on: at(12), now: at(0, 10, day: 25), clock: clock)
        XCTAssertEqual(TimeCounting.minutes(of: blocks), 10)
    }

    func testThinningKeepsEveryDaysBlocks() {
        var seed: UInt64 = 7
        var time = at(8, day: 20)
        var events: [Date] = []
        for _ in 0..<3000 {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            let roll = Int(seed >> 33)
            time += TimeInterval(roll % 50 == 0 ? 1800 + roll % 7200 : roll % 600)
            events.append(time)
        }
        let thin = Timebook.thinned(events, clock: clock)
        XCTAssertLessThan(thin.count, events.count / 2)
        for day in 20...31 {
            XCTAssertEqual(
                Timebook.logBlocks(thin, on: at(12, day: day), now: time, clock: clock),
                Timebook.logBlocks(events, on: at(12, day: day), now: time, clock: clock), "day \(day)")
        }
    }

    func testAutomaticRemindersFollowTheLimit() {
        var settings = Settings()
        XCTAssertEqual(settings.reminderMinutes, [60, 120, 180, 210, 240])
        settings.limitMinutes = 90
        XCTAssertEqual(settings.reminderMinutes, [60, 90])
        settings.customReminderMinutes = Settings.parseReminders("45, 90 x 45, 0, 9999")
        XCTAssertEqual(settings.reminderMinutes, [45, 90])
    }

    func testSettingsWithMissingKeysKeepDefaults() throws {
        let settings = try JSONDecoder().decode(Settings.self, from: Data(#"{"limitMinutes":120}"#.utf8))
        XCTAssertEqual(settings.limitMinutes, 120)
        XCTAssertFalse(settings.trackClaudeCode)
    }

    func testLogReaderTakesOnlyTimestampsAndReadsAppendedLines() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let folder = root.appendingPathComponent("-work-ClientA/sub")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appendingPathComponent("s.jsonl")
        let first = """
        {"type":"user","message":"say \\"timestamp\\":\\"2000-01-01T00:00:00Z\\"","timestamp":"2026-12-24T03:00:00.123Z"}
        {"type":"summary"}
        {"timestamp": "2026-12-24T03:10:00Z"}
        {"timestamp":"2026-12-24T03:2
        """
        try Data(first.utf8).write(to: file)
        let logs = ClaudeCodeLogs(root: root)
        let since = at(0)

        let before = await logs.events(since: since, projectFilter: "")
        XCTAssertEqual(before["-work-ClientA"]?.count, 2)  // the half-written line waits

        let handle = try FileHandle(forWritingTo: file)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data("0:00Z\"}\n".utf8))
        try handle.close()
        let after = await logs.events(since: since, projectFilter: "ClientA")
        XCTAssertEqual(after["-work-ClientA"]?.count, 3)

        let other = await logs.events(since: since, projectFilter: "ClientB")
        XCTAssertEqual(other, [:])
    }
}
