import Foundation
import XCTest
@testable import WickmeterCore

final class StatsTests: XCTestCase {
    private var clock: DayClock {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Dhaka")!
        return DayClock(calendar: calendar)
    }

    private func at(_ hour: Int, _ minute: Int = 0) -> Date {
        clock.calendar.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: hour, minute: minute))!
    }

    func testProjectNames() {
        XCTAssertEqual(ProjectName.of(label: "Client A: homepage"), "Client A")
        XCTAssertEqual(ProjectName.of(label: "  "), "Other")
        let folders: Set = ["/Users", "/Users/me", "/Users/me/sites", "/Users/me/sites/my-app", "/Users/me/my_tool"]
        func name(_ logFolder: String) -> String {
            ProjectName.of(logFolder: logFolder, home: "/Users/me", isFolder: folders.contains)
        }
        XCTAssertEqual(name("-Users-me-sites-my-app"), "my-app")
        XCTAssertEqual(name("-Users-me-my-tool"), "my_tool")
        XCTAssertEqual(name("-Users-me-gone-project"), "gone-project")
    }

    func testDayRecordSplitsByProjectAndCountsParallelWorkOnceInTotal() {
        var book = Timebook()
        book.start(label: "app: fix", at: at(9))
        book.checkActivity(now: at(9, 20), idleSeconds: 0)
        book.stop(at: at(9, 20))
        let logs = LogSnapshot(
            all: [at(9, 10), at(9, 30), at(9, 30)],
            byProject: ["App": [at(9, 10), at(9, 30)], "site": [at(9, 10), at(9, 30)]])
        let record = book.record(on: at(12), now: at(12), clock: clock, logs: logs)
        XCTAssertEqual(record.total, 30)
        XCTAssertEqual(record.projects, ["App": 30, "site": 20])
    }

    func testOldDaysNeverShrink() {
        var history = History()
        history.set(DayRecord(total: 100, projects: [:]), for: "2026-11-01", recent: false)
        history.set(DayRecord(total: 0, projects: [:]), for: "2026-11-01", recent: false)
        XCTAssertEqual(history.days["2026-11-01"]?.total, 100)
        history.set(DayRecord(total: 40, projects: [:]), for: "2026-11-01", recent: true)
        XCTAssertEqual(history.days["2026-11-01"]?.total, 40)
    }

    func testMonthStats() {
        var history = History()
        history.set(DayRecord(total: 300, projects: ["a": 200, "b": 100]), for: "2026-12-01", recent: true)
        history.set(DayRecord(total: 100, projects: ["b": 100]), for: "2026-12-02", recent: true)
        history.set(DayRecord(total: 999, projects: [:]), for: "2026-11-30", recent: true)
        let stats = MonthStats(month: "2026-12", history: history, limitMinutes: 240)
        XCTAssertEqual(stats.total, 400)
        XCTAssertEqual(stats.averagePerActiveDay, 200)
        XCTAssertEqual(stats.daysOverLimit, 1)
        XCTAssertEqual(stats.projects.map(\.name), ["a", "b"])
    }

    func testProjectAlertOncePerDay() {
        var book = Timebook()
        XCTAssertEqual(book.takeProjectAlerts(["a"], now: at(9), clock: clock), ["a"])
        XCTAssertEqual(book.takeProjectAlerts(["a", "b"], now: at(10), clock: clock), ["b"])
    }

    func testDataOfVersion010StillLoads() throws {
        let old = #"{"sessions":[],"state":{"stopped":{}},"addedMinutes":{"2026-12-24":15},"reminderDay":"","sentReminders":[]}"#
        let book = try JSONDecoder().decode(Timebook.self, from: Data(old.utf8))
        XCTAssertEqual(book.addedMinutes["2026-12-24"], 15)
    }
}
