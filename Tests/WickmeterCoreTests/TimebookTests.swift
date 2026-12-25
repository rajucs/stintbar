import Foundation
import XCTest
@testable import WickmeterCore

final class TimebookTests: XCTestCase {
    func testDataOfTheOldNameIsCopiedOnce() throws {
        let files = FileManager.default
        let support = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? files.removeItem(at: support) }
        let old = support.appendingPathComponent("Stintbar")
        try files.createDirectory(at: old, withIntermediateDirectories: true)
        try Data("old".utf8).write(to: old.appendingPathComponent("data.json"))

        let current = TimebookStore.dataDirectory(in: support)
        XCTAssertEqual(current.lastPathComponent, "Wickmeter")
        XCTAssertEqual(try String(contentsOf: current.appendingPathComponent("data.json"), encoding: .utf8), "old")

        try Data("new".utf8).write(to: current.appendingPathComponent("data.json"))
        _ = TimebookStore.dataDirectory(in: support)
        XCTAssertEqual(try String(contentsOf: current.appendingPathComponent("data.json"), encoding: .utf8), "new")
        XCTAssertTrue(files.fileExists(atPath: old.appendingPathComponent("data.json").path))
    }

    private var clock: DayClock {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Dhaka")!
        return DayClock(calendar: calendar)
    }

    private func at(_ hour: Int, _ minute: Int = 0, day: Int = 24) -> Date {
        clock.calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private func used(_ book: Timebook, now: Date) -> Double {
        book.usedMinutes(on: now, now: now, clock: clock)
    }

    /// Ticks once a minute while the user is at the keyboard.
    private func work(_ book: inout Timebook, from: Date, to: Date) {
        var now = from
        while now <= to {
            book.checkActivity(now: now, idleSeconds: 0)
            now += 60
        }
    }

    func testStartPauseResumeStopCountsOnlyRunningTime() {
        var book = Timebook()
        book.start(label: "Client A", at: at(9))
        work(&book, from: at(9), to: at(9, 20))
        book.pause(at: at(9, 20))
        book.start(label: "Client A", at: at(10))
        work(&book, from: at(10), to: at(10, 10))
        book.stop(at: at(10, 10))
        XCTAssertEqual(book.state, .stopped)
        XCTAssertEqual(book.sessions.count, 2)
        XCTAssertEqual(used(book, now: at(15)), 30)
    }

    func testRunningTimerCountsUpToNow() {
        var book = Timebook()
        book.start(label: "", at: at(9))
        XCTAssertEqual(used(book, now: at(9, 25)), 25)
    }

    func testIdleLongerThan30PausesAtLastActivity() {
        var book = Timebook()
        book.start(label: "A", at: at(9))
        work(&book, from: at(9), to: at(9, 10))
        XCTAssertFalse(book.checkActivity(now: at(9, 40), idleSeconds: 30 * 60))
        XCTAssertTrue(book.checkActivity(now: at(9, 41), idleSeconds: 31 * 60))
        XCTAssertEqual(book.state, .paused(label: "A"))
        XCTAssertEqual(used(book, now: at(12)), 10)
    }

    func testSleepIsNotCounted() {
        var book = Timebook()
        book.start(label: "", at: at(9))
        work(&book, from: at(9), to: at(9, 15))
        XCTAssertTrue(book.checkActivity(now: at(13), idleSeconds: 0))
        XCTAssertEqual(used(book, now: at(13)), 15)
    }

    func testStopRightAfterSleepDoesNotCountTheSleep() {
        var book = Timebook()
        book.start(label: "", at: at(9))
        work(&book, from: at(9), to: at(9, 15))
        book.stop(at: at(13))
        XCTAssertEqual(used(book, now: at(13)), 15)
    }

    func testSessionOverMidnightIsSplit() {
        var book = Timebook()
        book.start(label: "", at: at(23, 30))
        work(&book, from: at(23, 30), to: at(0, 20, day: 25))
        book.stop(at: at(0, 20, day: 25))
        XCTAssertEqual(book.usedMinutes(on: at(12), now: at(9, day: 25), clock: clock), 30)
        XCTAssertEqual(used(book, now: at(9, day: 25)), 20)
    }

    func testDayCanStartAtAnotherHour() {
        var late = clock
        late.startHour = 4
        XCTAssertEqual(late.key(for: at(3, 59, day: 25)), "2026-12-24")
        XCTAssertEqual(late.key(for: at(4, 0, day: 25)), "2026-12-25")
    }

    func testAddedTimeBelongsToTodayAndNeverGoesBelowZero() {
        var book = Timebook()
        book.add(minutes: 45, at: at(9), clock: clock)
        XCTAssertEqual(used(book, now: at(10)), 45)
        XCTAssertEqual(used(book, now: at(10, day: 25)), 0)
        book.add(minutes: -90, at: at(11), clock: clock)
        XCTAssertEqual(used(book, now: at(12)), 0)
    }

    func testReminderIsGivenOnceAndAgainTheNextDay() {
        var book = Timebook()
        let config = ReminderConfig()
        book.add(minutes: 61, at: at(9), clock: clock)
        XCTAssertEqual(book.takeReminder(now: at(9), config: config, clock: clock), 60)
        XCTAssertNil(book.takeReminder(now: at(10), config: config, clock: clock))
        book.add(minutes: 61, at: at(9, day: 25), clock: clock)
        XCTAssertEqual(book.takeReminder(now: at(9, day: 25), config: config, clock: clock), 60)
    }

    func testStoreRoundTripAndBrokenFileIsKept() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = TimebookStore(directory: directory)
        var book = Timebook()
        book.start(label: "A", at: at(9))
        try store.save(book)
        XCTAssertEqual(store.load(), book)

        try Data("not json".utf8).write(to: store.file)
        XCTAssertEqual(store.load(), Timebook())
        let names = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        XCTAssertTrue(names.contains { $0.hasPrefix("data.broken-") })
    }
}
