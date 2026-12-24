// SPDX-License-Identifier: MPL-2.0

import XCTest

final class HistoryTests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    @MainActor
    func testGridShowsDaysWithoutReadings() {
        let app = launch()
        let cells = days(app)
        XCTAssertTrue(cells.element(boundBy: 0).waitForExistence(timeout: 5))
        XCTAssertEqual(cells.element(boundBy: 0).label, "Today, Sunday, March 14, 行")
        XCTAssertEqual(cells.element(boundBy: 1).label, "Saturday, March 13, 疆")
        for index in 0 ..< 3 {
            let label = cells.element(boundBy: index).label
            for reading in ["xíng", "jiāng", "wù", "go", "okay"] {
                XCTAssertFalse(label.contains(reading), label)
            }
        }
        XCTAssertLessThan(app.staticTexts["March 2027"].frame.maxY, cells.element(boundBy: 0).frame.minY)
        // Five columns: cells 0-4 share a row, cell 5 starts the next.
        let tops = (0 ... 5).map { cells.element(boundBy: $0).frame.minY.rounded() }
        XCTAssertEqual(Set(tops.prefix(5)).count, 1)
        XCTAssertGreaterThan(tops[5], tops[0])
        let lefts = (0 ..< 5).map { cells.element(boundBy: $0).frame.minX }
        XCTAssertEqual(lefts, lefts.sorted())
        // February starts a new grid under its own heading.
        let february = app.staticTexts["February 2027"]
        if !february.isHittable { app.swipeUp() }
        XCTAssertGreaterThan(february.frame.minY, cells.element(boundBy: 13).frame.maxY)
        XCTAssertLessThan(february.frame.maxY, cells.element(boundBy: 14).frame.minY)
    }

    @MainActor
    func testGridAdaptsToAccessibilityText() {
        let app = launch(contentSize: "UICTContentSizeCategoryAccessibilityXXXL")
        let cells = days(app)
        XCTAssertTrue(cells.element(boundBy: 0).waitForExistence(timeout: 5))
        let tops = (0 ... 3).map { cells.element(boundBy: $0).frame.minY.rounded() }
        XCTAssertEqual(Set(tops.prefix(3)).count, 1)
        XCTAssertGreaterThan(tops[3], tops[0])
        let window = app.windows.firstMatch.frame
        for index in 0 ..< 3 {
            XCTAssertTrue(window.contains(cells.element(boundBy: index).frame))
        }
    }

    @MainActor
    func testTappingADayOpensItsLesson() {
        let app = launch()
        open(1, in: app)
        XCTAssertEqual(canvas(app).label, "疆")
        // A page off screen still answers queries, so check where it is.
        XCTAssertTrue(app.windows.firstMatch.frame.contains(canvas(app).frame), "The tapped day is the one on screen")
        XCTAssertTrue(app.staticTexts["Saturday, March 13"].exists)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        open(29, in: app)
        XCTAssertEqual(canvas(app).label, "作")
        XCTAssertTrue(app.staticTexts["Saturday, February 13"].exists)
    }

    @MainActor
    func testSwipingMovesBetweenAdjacentDaysAndStopsAtTheEnds() {
        let app = launch()
        open(1, in: app)
        let canvas = canvas(app)
        app.swipeRight()
        waitForDate("Sunday, March 14", in: app)
        XCTAssertEqual(canvas.label, "行")
        XCTAssertFalse(app.buttons["Next day"].isEnabled)
        XCTAssertTrue(app.buttons["Previous day"].isEnabled)
        app.swipeRight()
        XCTAssertEqual(canvas.label, "行", "Today is the newest end")
        app.swipeLeft()
        waitForDate("Saturday, March 13", in: app)
        app.swipeLeft()
        waitForDate("Friday, March 12", in: app)
        XCTAssertEqual(canvas.label, "勿")
        app.buttons["Next day"].tap()
        waitForDate("Saturday, March 13", in: app)
        XCTAssertEqual(canvas.label, "疆")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        open(29, in: app)
        XCTAssertFalse(app.buttons["Previous day"].isEnabled)
        XCTAssertTrue(app.buttons["Next day"].isEnabled)
        app.swipeLeft()
        XCTAssertTrue(app.staticTexts["Saturday, February 13"].exists, "The oldest day is the other end")
    }

    @MainActor
    func testSwipingCrossesMonths() {
        let app = launch()
        open(14, in: app)
        XCTAssertTrue(app.staticTexts["Sunday, February 28"].exists)
        app.swipeRight()
        waitForDate("Monday, March 1", in: app)
        XCTAssertFalse(app.staticTexts["Sunday, February 28"].exists)
    }

    @MainActor
    func testArrowsFollowTheGridOrder() {
        let app = launch()
        open(14, in: app)
        let next = app.buttons["Next day"]
        let previous = app.buttons["Previous day"]
        XCTAssertLessThan(next.frame.midX, previous.frame.midX, "The newer day is on the left, as in the grid")
        next.tap()
        waitForDate("Monday, March 1", in: app)
        previous.tap()
        waitForDate("Sunday, February 28", in: app)
    }

    @MainActor
    func testChangingDayResetsWriting() throws {
        let app = launch()
        open(1, in: app)
        let counter = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Stroke '")).firstMatch
        XCTAssertTrue(counter.waitForExistence(timeout: 5))
        let total = try XCTUnwrap(try Int(XCTUnwrap(counter.label.split(separator: " ").last)))
        app.buttons["Previous stroke"].tap()
        XCTAssertEqual(counter.label, "Stroke \(total - 1) of \(total)")
        app.swipeRight()
        waitForDate("Sunday, March 14", in: app)
        app.swipeLeft()
        waitForDate("Saturday, March 13", in: app)
        XCTAssertEqual(counter.label, "Stroke \(total) of \(total)")
    }

    @MainActor
    private func launch(contentSize: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["UITEST_HANZI_ONLY"] = "1"
        let date = Calendar(identifier: .gregorian).date(from: DateComponents(year: 2027, month: 3, day: 14, hour: 12))!
        app.launchEnvironment["UITEST_LESSON_TIME"] = String(date.timeIntervalSince1970)
        // The labels and headings spell out dates, so pin the locale.
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        if let contentSize { app.launchArguments += ["-UIPreferredContentSizeCategoryName", contentSize] }
        app.launch()
        app.tabBars.buttons["History"].tap()
        return app
    }

    private func days(_ app: XCUIApplication) -> XCUIElementQuery {
        app.buttons.matching(identifier: "historyDay")
    }

    /// Fail with the dates on screen, because CI logs show nothing else about a missing page.
    private func waitForDate(_ date: String, in app: XCUIApplication, line: UInt = #line) {
        guard !app.staticTexts[date].waitForExistence(timeout: 10) else { return }
        let seen = app.staticTexts.allElementsBoundByIndex.map(\.label).joined(separator: " | ")
        XCTFail("Expected \(date), saw: \(seen)", line: line)
    }

    private func canvas(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)["strokeCanvas"].firstMatch
    }

    /// Scroll the grid until the day at `index` shows, then open it.
    @MainActor
    private func open(_ index: Int, in app: XCUIApplication) {
        let cell = days(app).element(boundBy: index)
        XCTAssertTrue(days(app).element(boundBy: 0).waitForExistence(timeout: 5))
        // The grid is lazy, so a far cell exists only once it nears the screen.
        for _ in 0 ..< 5 where !(cell.exists && cell.isHittable) { app.swipeUp() }
        cell.tap()
    }
}
