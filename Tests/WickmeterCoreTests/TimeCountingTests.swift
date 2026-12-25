import Foundation
import XCTest
@testable import WickmeterCore

/// Same cases as `CountedMinutes` in test_timebox.py.
final class TimeCountingTests: XCTestCase {
    private func at(_ hour: Int, _ minute: Int = 0) -> Date {
        let parts = DateComponents(year: 2026, month: 12, day: 24, hour: hour, minute: minute)
        return Calendar(identifier: .gregorian).date(from: parts)!
    }

    private func counted(_ events: [Date], now: Date) -> Double {
        TimeCounting.countedMinutes(events: events, now: now)
    }

    func testNoEvents() {
        XCTAssertEqual(counted([], now: at(12)), 0)
    }

    func testOneBlock() {
        XCTAssertEqual(counted([at(9), at(9, 20), at(9, 50)], now: at(15)), 50)
    }

    func testGapLongerThan30IsNotCounted() {
        let events = [at(9), at(9, 20), at(10, 0), at(10, 10)]  // 20 min, 40 min pause, 10 min
        XCTAssertEqual(counted(events, now: at(15)), 30)
    }

    func testGapOfExactly30StaysInTheBlock() {
        XCTAssertEqual(counted([at(9), at(9, 30)], now: at(15)), 30)
    }

    func testRunningBlockCountsUpToNow() {
        XCTAssertEqual(counted([at(9), at(9, 10)], now: at(9, 25)), 25)
    }

    func testColdSessionIsNotStretchedToNow() {
        XCTAssertEqual(counted([at(9), at(9, 10)], now: at(12)), 10)
    }

    func testOrderDoesNotMatter() {
        XCTAssertEqual(counted([at(9, 40), at(9), at(9, 20)], now: at(15)), 40)
    }
}
