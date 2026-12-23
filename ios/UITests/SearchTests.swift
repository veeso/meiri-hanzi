import XCTest

final class SearchTests: XCTestCase {
    @MainActor
    private func launch() -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        let cal = Calendar(identifier: .gregorian)
        let date = cal.date(from: DateComponents(year: 2027, month: 3, day: 14, hour: 12))!
        app.launchEnvironment["UITEST_LESSON_TIME"] = String(date.timeIntervalSince1970)
        app.launchEnvironment["UITEST_SETTINGS"] = "clear"
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        addTeardownBlock { @MainActor in
            app.terminate()
            app.launch()
            app.terminate()
        }
        return app
    }

    @MainActor
    func testLookupKeepsTheActiveDayAndCanBookmark() {
        let app = launch()
        let tabs = app.tabBars.buttons
        XCTAssertTrue(tabs["Search"].waitForExistence(timeout: 5))
        XCTAssertGreaterThan(tabs["Search"].frame.midX, tabs["History"].frame.midX)
        tabs["History"].tap()
        app.buttons.matching(identifier: "historyDay").element(boundBy: 1).tap()
        XCTAssertTrue(app.staticTexts["Saturday, March 13"].waitForExistence(timeout: 5))
        tabs["Search"].tap()
        let field = app.textFields["hanziQuery"]
        field.tap()
        field.typeText("学")
        let row = app.buttons["searchLesson"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertEqual(row.label, "学, xué, learn; study")
        row.tap()
        let canvas = app.descendants(matching: .any)["strokeCanvas"].firstMatch
        XCTAssertTrue(canvas.waitForExistence(timeout: 5))
        XCTAssertEqual(canvas.label, "学")
        XCTAssertTrue(app.buttons["Listen to xué"].exists)
        XCTAssertFalse(app.staticTexts["lessonCollection"].exists)
        XCTAssertFalse(app.staticTexts["Sunday, March 14"].exists)
        XCTAssertFalse(app.buttons["Previous day"].exists)
        let mark = app.buttons["lessonBookmark"]
        XCTAssertEqual(mark.label, "Save character")
        mark.tap()
        XCTAssertEqual(mark.label, "Remove from Saved")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertEqual(field.value as? String, "学")
        tabs["Saved"].tap()
        XCTAssertEqual(app.buttons["savedLesson"].label, "学, xué, learn; study")
        tabs["History"].tap()
        XCTAssertTrue(app.staticTexts["Saturday, March 13"].waitForExistence(timeout: 5))
        XCTAssertEqual(canvas.label, "疆")
        tabs["Today"].tap()
        XCTAssertTrue(app.staticTexts["Sunday, March 14"].waitForExistence(timeout: 5))
        XCTAssertEqual(canvas.label, "行")
    }

    @MainActor
    func testRecoveryAndSubmissionOutsideTheSelection() {
        let app = launch()
        app.buttons["Settings"].tap()
        app.buttons["HSK 1"].tap()
        app.buttons["Everyday Chinese"].tap()
        app.buttons["Done"].tap()
        app.tabBars.buttons["Search"].tap()
        let field = app.textFields["hanziQuery"]
        XCTAssertTrue(app.staticTexts["Find a character"].waitForExistence(timeout: 5))
        field.tap()
        field.typeText("龘")
        XCTAssertTrue(app.staticTexts["No lesson for “龘”"].waitForExistence(timeout: 5))
        field.typeText("学")
        XCTAssertTrue(app.staticTexts["Enter one Hanzi"].waitForExistence(timeout: 5))
        XCTAssertEqual(field.value as? String, "龘学")
        XCTAssertFalse(app.buttons["searchLesson"].exists)
        app.buttons["clearHanzi"].tap()
        XCTAssertTrue(app.staticTexts["Find a character"].waitForExistence(timeout: 5))
        field.typeText("疆\n")
        let canvas = app.descendants(matching: .any)["strokeCanvas"].firstMatch
        XCTAssertTrue(canvas.waitForExistence(timeout: 5))
        XCTAssertEqual(canvas.label, "疆")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertEqual(field.value as? String, "疆")
    }
}
