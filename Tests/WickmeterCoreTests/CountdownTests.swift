import XCTest
@testable import WickmeterCore

final class CountdownTests: XCTestCase {
    private func countdown(_ used: Double) -> Countdown {
        Countdown(usedMinutes: used, limitMinutes: 240)
    }

    func testTimeLeft() {
        XCTAssertEqual(countdown(161).text, "1:19")
        XCTAssertEqual(countdown(161).level, .normal)
    }

    func testAmberInTheLast30Minutes() {
        XCTAssertEqual(countdown(209).level, .normal)
        XCTAssertEqual(countdown(210).level, .warning)
    }

    func testCandleBurnsDownWithTheBudget() {
        XCTAssertEqual(countdown(0).fractionLeft, 1)
        XCTAssertEqual(countdown(60).fractionLeft, 0.75)
        XCTAssertEqual(countdown(300).fractionLeft, 0)
    }

    func testRedAtAndPastTheLimit() {
        XCTAssertEqual(countdown(240).text, "0:00")
        XCTAssertEqual(countdown(240).level, .over)
        XCTAssertEqual(countdown(250).text, "+0:10")
        XCTAssertEqual(countdown(250).level, .over)
    }
}
