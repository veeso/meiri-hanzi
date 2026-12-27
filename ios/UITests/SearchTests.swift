// SPDX-License-Identifier: MPL-2.0

import XCTest

final class SearchTests: XCTestCase {
    @MainActor
    private func launch(hanziOnly: Bool = true) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        let cal = Calendar(identifier: .gregorian)
        let date = cal.date(from: DateComponents(year: 2027, month: 3, day: 14, hour: 12))!
        app.launchEnvironment["UITEST_LESSON_TIME"] = String(date.timeIntervalSince1970)
        app.launchEnvironment["UITEST_SETTINGS"] = "clear"
        if hanziOnly { app.launchEnvironment["UITEST_HANZI_ONLY"] = "1" }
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
    func testExploreWordAndBothCharacters() {
        for enabled in [true, false] {
            let app = launch(hanziOnly: false)
            defer { app.terminate() }
            if !enabled {
                app.buttons["Settings"].tap()
                let toggle = app.switches["Include words in daily lessons"]
                for _ in 0 ..< 4 where !toggle.isHittable {
                    app.swipeUp()
                }
                toggle.switches.firstMatch.tap()
                app.buttons["Done"].tap()
            }
            let tabs = app.tabBars.buttons
            tabs["Search"].tap()
            let field = app.textFields["hanziQuery"]
            field.tap()
            field.typeText("学")
            app.buttons.matching(identifier: "searchLesson").firstMatch.tap()
            let student = app.buttons.matching(identifier: "commonWord")
                .matching(NSPredicate(format: "label BEGINSWITH %@", "学生")).firstMatch
            for _ in 0 ..< 4 where !student.isHittable {
                app.swipeUp()
            }
            student.tap()
            let title = app.staticTexts["wordSpelling"]
            XCTAssertTrue(title.waitForExistence(timeout: 5))
            XCTAssertEqual(title.label, "学生")
            for text in ["HSK 1", "xuéshēng", "student", "她是大学里的学生。",
                         "Tā shì dàxué lǐ de xuéshēng.", "She is a student at the university."]
            {
                XCTAssertTrue(app.staticTexts[text].exists, text)
            }
            XCTAssertTrue(app.buttons["Listen to xuéshēng"].exists)
            let card = app.buttons["openWordCharacter"]
            XCTAssertEqual(card.label, "Open 学")
            card.swipeLeft()
            XCTAssertTrue(app.buttons["生"].isSelected)
            XCTAssertTrue(title.isHittable)
            for character in ["生", "学"] {
                app.buttons[character].tap()
                XCTAssertEqual(card.label, "Open \(character)")
                card.tap()
                let canvas = app.descendants(matching: .any)["strokeCanvas"].firstMatch
                XCTAssertTrue(canvas.waitForExistence(timeout: 5))
                XCTAssertEqual(canvas.label, character)
                app.navigationBars.buttons.element(boundBy: 0).tap()
                XCTAssertTrue(title.waitForExistence(timeout: 5))
            }
            tabs["Today"].tap()
            let current = app.descendants(matching: .any)[enabled ? "wordSpelling" : "strokeCanvas"].firstMatch
            XCTAssertEqual(current.label, enabled ? "打滚" : "行")
        }
    }

    @MainActor
    func testDirectWordSearch() {
        let app = launch()
        app.tabBars.buttons["Search"].tap()
        let field = app.textFields["hanziQuery"]
        let row = app.buttons["searchLesson"]
        let title = app.staticTexts["wordSpelling"]
        field.tap()
        field.typeText("xuesheng\n")
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertEqual(row.label, "学生, xuéshēng, student")
        XCTAssertFalse(title.exists)
        row.tap()
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(title.label, "学生")
        let bookmark = app.buttons["lessonBookmark"]
        XCTAssertEqual(bookmark.label, "Save word")
        bookmark.tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertEqual(field.value as? String, "xuesheng")
        app.buttons["clearHanzi"].tap()
        field.tap()
        field.typeText("学生\n")
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(title.label, "学生")
        XCTAssertEqual(bookmark.label, "Remove from Saved")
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
        let row = app.buttons.matching(identifier: "searchLesson").firstMatch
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
        XCTAssertTrue(app.staticTexts["Find a character or word"].waitForExistence(timeout: 5))
        XCTAssertEqual(field.placeholderValue, "Hanzi or pinyin")
        XCTAssertTrue(app.staticTexts["Enter simplified Hanzi or pinyin, with or without tones."].exists)
        field.tap()
        field.typeText("龘")
        XCTAssertTrue(app.staticTexts["No lesson for “龘”"].waitForExistence(timeout: 5))
        field.typeText("学")
        XCTAssertTrue(app.staticTexts["No results for “龘学”"].waitForExistence(timeout: 5))
        XCTAssertEqual(field.value as? String, "龘学")
        XCTAssertFalse(app.buttons["searchLesson"].exists)
        field.typeText("1")
        XCTAssertTrue(app.staticTexts["Enter Hanzi or pinyin"].waitForExistence(timeout: 5))
        app.buttons["clearHanzi"].tap()
        XCTAssertTrue(app.staticTexts["Find a character or word"].waitForExistence(timeout: 5))
        field.typeText("疆\n")
        let canvas = app.descendants(matching: .any)["strokeCanvas"].firstMatch
        XCTAssertTrue(canvas.waitForExistence(timeout: 5))
        XCTAssertEqual(canvas.label, "疆")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertEqual(field.value as? String, "疆")
    }

    @MainActor
    func testPinyinSubmitAndRecovery() {
        let app = launch()
        app.tabBars.buttons["Search"].tap()
        let field = app.textFields["hanziQuery"]
        field.tap()
        field.typeText("xyz")
        XCTAssertTrue(app.staticTexts["No results for “xyz”"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Try another character, word or pinyin spelling."].exists)
        let clear = app.buttons["clearHanzi"]
        clear.tap()
        XCTAssertTrue(app.staticTexts["Find a character or word"].waitForExistence(timeout: 5))
        field.typeText("ri\n")
        let row = app.buttons.matching(identifier: "searchLesson").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertEqual(row.label, "日, rì, sun; day")
        XCTAssertFalse(app.buttons["lessonBookmark"].exists)
        clear.tap()
        field.tap()
        field.typeText("ba\n")
        let grouped = app.buttons.matching(NSPredicate(format: "label == %@", "吧, ba, suggestion particle, bā, bar")).firstMatch
        XCTAssertTrue(grouped.waitForExistence(timeout: 5))
        clear.tap()
        field.tap()
        field.typeText("háng\n")
        let rows = app.buttons.matching(identifier: "searchLesson")
        XCTAssertTrue(rows.matching(NSPredicate(format: "label == %@", "行, háng, row; profession")).firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(rows.matching(NSPredicate(format: "label BEGINSWITH %@", "夯")).firstMatch.exists)
    }

    @MainActor
    func testAlternateReadingOpensOriginalLesson() {
        let app = launch()
        app.tabBars.buttons["Search"].tap()
        let field = app.textFields["hanziQuery"]
        field.tap()
        field.typeText("hang\n")
        let rows = app.buttons.matching(identifier: "searchLesson")
        let row = rows.matching(NSPredicate(format: "label == %@", "行, háng, row; profession")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(rows.count, 1)
        row.tap()
        XCTAssertTrue(app.buttons["Listen to xíng"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Listen to háng"].exists)
        XCTAssertEqual(app.buttons["lessonBookmark"].label, "Save character")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertEqual(field.value as? String, "hang")
    }

    @MainActor
    func testOneStrokePracticeCompletesAndReturnsToSearchLesson() {
        for reduced in [false, true] {
            let app = launch()
            app.terminate()
            app.launchEnvironment["UITEST_REDUCE_MOTION"] = reduced ? "1" : "0"
            app.launch()
            app.tabBars.buttons["Search"].tap()
            let field = app.textFields["hanziQuery"]
            field.tap()
            field.typeText("一")
            app.buttons.matching(identifier: "searchLesson").firstMatch.tap()
            let grid = app.descendants(matching: .any)["strokeCanvas"].firstMatch
            XCTAssertEqual(grid.label, "一")
            app.buttons["Practice writing"].tap()
            let left = grid.coordinate(withNormalizedOffset: CGVector(dx: 0.12, dy: 0.50))
            let right = grid.coordinate(withNormalizedOffset: CGVector(dx: 0.90, dy: 0.49))
            right.press(forDuration: 0.05, thenDragTo: left)
            let count = app.staticTexts["practiceCount"]
            XCTAssertEqual(count.label, "0 of 1 stroke written")
            left.press(forDuration: 0.05, thenDragTo: right)
            XCTAssertEqual(count.label, "Complete · 1 of 1 stroke")
            app.buttons["Done"].tap()
            XCTAssertTrue(app.buttons["Replay stroke order"].waitForExistence(timeout: 3))
            XCTAssertEqual(grid.label, "一")
            app.terminate()
        }
    }

    @MainActor
    func testNewResultsStartAtTheTop() {
        let app = launch()
        app.tabBars.buttons["Search"].tap()
        let field = app.textFields["hanziQuery"]
        field.tap()
        field.typeText("ji")
        let list = app.scrollViews.firstMatch
        let rows = app.buttons.matching(identifier: "searchLesson")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 5))
        let top = rows.firstMatch.frame.minY
        // Drag above the keyboard, which covers the lower half of the list.
        for _ in 0 ..< 2 {
            let start = list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45))
            start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -250)))
        }
        XCTAssertLessThan(rows.firstMatch.frame.minY, top)
        field.typeText("n")
        let first = rows.matching(NSPredicate(format: "label CONTAINS %@", "jīn")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        XCTAssertEqual(rows.element(boundBy: 0).frame.minY, top, accuracy: 1)
    }

    @MainActor
    func testPrefixSubmitRequiresExactSpelling() {
        let app = launch()
        app.tabBars.buttons["Search"].tap()
        let field = app.textFields["hanziQuery"]
        let rows = app.buttons.matching(identifier: "searchLesson")
        field.tap()
        field.typeText("一丝\n")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(rows.firstMatch.label.hasPrefix("一丝不苟,"))
        app.buttons["clearHanzi"].tap()
        field.tap()
        field.typeText("苹")
        XCTAssertTrue(rows.element(boundBy: 1).waitForExistence(timeout: 5))
        XCTAssertTrue(rows.firstMatch.label.hasPrefix("苹,"))
        XCTAssertTrue(rows.element(boundBy: 1).label.hasPrefix("苹果,"))
        field.typeText("果\n")
        let title = app.staticTexts["wordSpelling"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(title.label, "苹果")
    }
}
