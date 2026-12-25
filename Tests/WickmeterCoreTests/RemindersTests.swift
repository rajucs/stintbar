import XCTest
@testable import WickmeterCore

/// Same cases as `Reminders` in test_timebox.py.
final class RemindersTests: XCTestCase {
    private func due(_ used: Double, _ alreadySent: [Int]) -> DueReminders {
        Reminders.due(usedMinutes: used, config: ReminderConfig(), alreadySent: alreadySent)
    }

    func testNothingBeforeTheFirstThreshold() {
        XCTAssertEqual(due(59, []), DueReminders(top: nil, keys: []))
    }

    func testFirstCrossing() {
        XCTAssertEqual(due(61, []), DueReminders(top: 60, keys: [60]))
    }

    func testNotRepeated() {
        XCTAssertEqual(due(65, [60]), DueReminders(top: nil, keys: []))
    }

    func testSkippedThresholdsSendOneReminderForTheHighest() {
        XCTAssertEqual(due(185, []), DueReminders(top: 180, keys: [60, 120, 180]))
    }

    func testLimitReached() {
        XCTAssertEqual(due(241, [60, 120, 180, 210]).top, 240)
    }

    func testOvertimeRemindersEvery30Minutes() {
        let done = [60, 120, 180, 210, 240]
        XCTAssertNil(due(265, done).top)
        XCTAssertEqual(due(271, done).top, 270)
        XCTAssertNil(due(280, done + [270]).top)
        XCTAssertEqual(due(301, done + [270]).top, 300)
    }
}
