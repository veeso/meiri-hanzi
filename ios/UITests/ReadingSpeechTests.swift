// SPDX-License-Identifier: MPL-2.0

import XCTest

final class ReadingSpeechTests: XCTestCase {
    /// The bundled Everyday order assigns 行 to March 14, 2027.
    @MainActor
    func testEachReadingHasItsOwnListenButton() throws {
        let app = XCUIApplication()
        app.launchEnvironment["UITEST_HANZI_ONLY"] = "1"
        let lesson = try XCTUnwrap(Calendar(identifier: .gregorian).date(from: DateComponents(year: 2027, month: 3, day: 14, hour: 12)))
        app.launchEnvironment["UITEST_LESSON_TIME"] = String(lesson.timeIntervalSince1970)
        app.launch()

        XCTAssertTrue(app.buttons["Listen to xíng"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Other readings"].exists)
        XCTAssertTrue(app.staticTexts["háng"].exists)
        XCTAssertTrue(app.staticTexts["row; profession"].exists)
        XCTAssertTrue(app.buttons["Listen to háng"].exists)
    }
}
