import XCTest
@testable import WickmeterCore

/// Same cases as `Text` in test_timebox.py.
final class TimeTextTests: XCTestCase {
    func testDuration() {
        XCTAssertEqual(TimeText.duration(minutes: 133), "2h 13m")
        XCTAssertEqual(TimeText.duration(minutes: 240), "4h 00m")
    }

    func testSummary() {
        XCTAssertEqual(
            TimeText.summary(usedMinutes: 133, limitMinutes: 240),
            "Today 2h 13m of 4h 00m. 1h 47m left.")
        XCTAssertEqual(
            TimeText.summary(usedMinutes: 250, limitMinutes: 240),
            "Today 4h 10m of 4h 00m. Over by 0h 10m.")
    }
}
