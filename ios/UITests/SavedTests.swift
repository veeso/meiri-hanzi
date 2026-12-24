// SPDX-License-Identifier: MPL-2.0

import XCTest

final class SavedTests: XCTestCase {
    @MainActor
    override func setUp() async throws {
        try await super.setUp()
        continueAfterFailure = false
        launch(clear: true).terminate()
        addTeardownBlock { @MainActor in self.launch(clear: true).terminate() }
    }

    @MainActor
    private func launch(offset: Int = 0, clear: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        let cal = Calendar(identifier: .gregorian)
        let date = cal.date(from: DateComponents(year: 2027, month: 3, day: 14, hour: 12))!
        let now = cal.date(byAdding: .day, value: offset, to: date)!
        app.launchEnvironment["UITEST_LESSON_TIME"] = String(now.timeIntervalSince1970)
        if clear { app.launchEnvironment["UITEST_SETTINGS"] = "clear" }
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        return app
    }

    @MainActor
    func testToolbarFollowsActiveDayAndSavedOrder() {
        let app = launch()
        let tabs = app.tabBars.buttons
        let mark = app.buttons["lessonBookmark"]
        XCTAssertTrue(mark.waitForExistence(timeout: 5))
        XCTAssertEqual(mark.label, "Save character")
        XCTAssertLessThan(mark.frame.midX, app.buttons["Settings"].frame.midX)
        mark.tap()
        tabs["History"].tap()
        app.buttons.matching(identifier: "historyDay").element(boundBy: 0).tap()
        XCTAssertTrue(mark.waitForExistence(timeout: 5))
        XCTAssertEqual(mark.label, "Remove from Saved")
        XCTAssertLessThan(mark.frame.midX, app.buttons["Next day"].frame.midX)
        app.swipeLeft()
        XCTAssertTrue(app.staticTexts["Saturday, March 13"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons.matching(identifier: "lessonBookmark").count, 1)
        XCTAssertEqual(mark.label, "Save character")
        mark.tap()
        app.buttons["Next day"].tap()
        XCTAssertTrue(app.staticTexts["Sunday, March 14"].waitForExistence(timeout: 5))
        XCTAssertEqual(mark.label, "Remove from Saved")
        tabs["Saved"].tap()
        let rows = app.buttons.matching(identifier: "savedLesson")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(rows.count, 2)
        XCTAssertTrue(rows.element(boundBy: 0).label.hasPrefix("疆, "))
        XCTAssertEqual(rows.element(boundBy: 1).label, "行, xíng, go; okay")
    }

    @MainActor
    func testRemovalKeepsLessonOpenAndHistoryIntact() {
        let app = launch()
        let tabs = app.tabBars.buttons
        let labels = tabs.allElementsBoundByIndex.map(\.label)
        XCTAssertTrue(zip(labels, labels.dropFirst()).contains { $0.0 == "Saved" && $0.1 == "History" })
        app.buttons["lessonBookmark"].tap()
        tabs["Saved"].tap()
        app.buttons["savedLesson"].tap()
        XCTAssertTrue(app.buttons["Listen to háng"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Sunday, March 14"].exists)
        XCTAssertFalse(app.staticTexts["lessonCollection"].exists)
        XCTAssertFalse(app.buttons["Next day"].exists)
        app.buttons["lessonBookmark"].tap()
        XCTAssertEqual(app.buttons["lessonBookmark"].label, "Save character")
        XCTAssertTrue(app.buttons["Listen to xíng"].exists)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.staticTexts["No saved characters"].waitForExistence(timeout: 5))
        tabs["History"].tap()
        let first = app.buttons.matching(identifier: "historyDay").element(boundBy: 0)
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        XCTAssertEqual(first.label, "Today, Sunday, March 14, 行")
        first.tap()
        XCTAssertEqual(app.buttons["lessonBookmark"].label, "Save character")
        app.terminate()
        let again = launch()
        again.tabBars.buttons["Saved"].tap()
        XCTAssertTrue(again.staticTexts["No saved characters"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testRelaunchPastWindowAndCollectionChange() {
        let app = launch()
        app.tabBars.buttons["History"].tap()
        app.buttons.matching(identifier: "historyDay").element(boundBy: 1).tap()
        app.buttons["lessonBookmark"].tap()
        app.terminate()
        // March 13 is now exactly 30 days old, outside offsets 0 ... 29.
        let again = launch(offset: 29)
        let row = again.buttons["savedLesson"]
        again.tabBars.buttons["Saved"].tap()
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.hasPrefix("疆, "))
        again.tabBars.buttons["Today"].tap()
        again.buttons["Settings"].tap()
        again.buttons["HSK 1"].tap()
        again.buttons["Everyday Chinese"].tap()
        again.buttons["Done"].tap()
        again.tabBars.buttons["Saved"].tap()
        row.tap()
        let canvas = again.descendants(matching: .any)["strokeCanvas"].firstMatch
        XCTAssertTrue(canvas.waitForExistence(timeout: 5))
        XCTAssertEqual(canvas.label, "疆")
    }
}
