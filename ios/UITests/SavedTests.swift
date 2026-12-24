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
    private func launch(offset: Int = 0, clear: Bool = false, hanziOnly: Bool = true) -> XCUIApplication {
        let app = XCUIApplication()
        if hanziOnly { app.launchEnvironment["UITEST_HANZI_ONLY"] = "1" }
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
        XCTAssertTrue(app.staticTexts["Nothing saved yet"].waitForExistence(timeout: 5))
        tabs["History"].tap()
        let first = app.buttons.matching(identifier: "historyDay").element(boundBy: 0)
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        XCTAssertEqual(first.label, "Today, Sunday, March 14, 行")
        first.tap()
        XCTAssertEqual(app.buttons["lessonBookmark"].label, "Save character")
        app.terminate()
        let again = launch()
        again.tabBars.buttons["Saved"].tap()
        XCTAssertTrue(again.staticTexts["Nothing saved yet"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testWordsAreSavedAmongCharacters() {
        // With words on, March 14 teaches 打滚 and March 13 teaches 福.
        let app = launch(hanziOnly: false)
        let tabs = app.tabBars.buttons
        let mark = app.buttons["lessonBookmark"]
        XCTAssertTrue(mark.waitForExistence(timeout: 5))
        XCTAssertEqual(mark.label, "Save word")
        mark.tap()
        tabs["History"].tap()
        app.buttons.matching(identifier: "historyDay").element(boundBy: 0).tap()
        XCTAssertTrue(mark.waitForExistence(timeout: 5))
        XCTAssertEqual(mark.label, "Remove from Saved")
        app.buttons["Previous day"].tap()
        XCTAssertTrue(app.staticTexts["Saturday, March 13"].waitForExistence(timeout: 5))
        mark.tap()

        tabs["Saved"].tap()
        let rows = app.buttons.matching(identifier: "savedLesson")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(rows.count, 2)
        XCTAssertTrue(rows.element(boundBy: 0).label.hasPrefix("福, "))
        XCTAssertEqual(rows.element(boundBy: 1).label, "打滚, dǎgǔn, to roll around")

        // A word opened from a character lesson has its own bookmark.
        rows.element(boundBy: 0).tap()
        let common = app.buttons.matching(identifier: "commonWord")
            .matching(NSPredicate(format: "label BEGINSWITH %@", "幸福")).firstMatch
        for _ in 0 ..< 5 where !common.isHittable {
            app.swipeUp()
        }
        common.tap()
        XCTAssertTrue(app.staticTexts["wordSpelling"].waitForExistence(timeout: 5))
        XCTAssertEqual(mark.label, "Save word")
        mark.tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(rows.count, 3)
        XCTAssertTrue(rows.element(boundBy: 0).label.hasPrefix("幸福, "))
        app.terminate()

        let again = launch(hanziOnly: false)
        again.tabBars.buttons["Saved"].tap()
        let saved = again.buttons.matching(identifier: "savedLesson")
        XCTAssertTrue(saved.firstMatch.waitForExistence(timeout: 5))
        saved.element(boundBy: 2).tap()
        let title = again.staticTexts["wordSpelling"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(title.label, "打滚")
        XCTAssertFalse(again.staticTexts["Sunday, March 14"].exists)
        // Removing it keeps the lesson open.
        again.buttons["lessonBookmark"].tap()
        XCTAssertEqual(again.buttons["lessonBookmark"].label, "Save word")
        XCTAssertTrue(title.exists)
        again.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(saved.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(saved.count, 2)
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
