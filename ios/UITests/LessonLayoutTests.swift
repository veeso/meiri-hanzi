// SPDX-License-Identifier: MPL-2.0

import XCTest

final class LessonLayoutTests: XCTestCase {
    // The bundled Everyday order assigns 行 to March 14, 2027.
    private static let lessonDate = DateComponents(year: 2027, month: 3, day: 14, hour: 12)
    private static let lessonWithExamples = """
    [{"character":"行",
      "readings":[{"pinyin":"xíng","meanings":["go","okay"]},
                  {"pinyin":"háng","meanings":["row","profession"],"audioOverride":"航"}],
      "words":[{"chinese":"银行","pinyin":"yínháng","english":"bank"},
               {"chinese":"行人","pinyin":"xíngrén","english":"someone walking along a busy city street"},
               {"chinese":"不行","pinyin":"bùxíng","english":"won't do"}],
      "sentence":{"chinese":"行吗？","pinyin":"Xíng ma?","english":"Is that okay?"}}]
    """

    private static let lessonWithoutExamples = """
    [{"character":"行",
      "readings":[{"pinyin":"xíng","meanings":["go","okay"]}],
      "words":[],
      "sentence":null}]
    """

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    @MainActor
    func testCommonWordsFollowReadingsOnBothRoutes() {
        for fromHistory in [false, true] {
            let app = launch(fromHistory: fromHistory, lessons: Self.lessonWithExamples)
            defer { app.terminate() }
            let words = app.descendants(matching: .any).matching(identifier: "commonWord")
            XCTAssertTrue(app.staticTexts["Common words"].waitForExistence(timeout: 5))
            XCTAssertEqual(words.count, 3)
            let labels = (0 ..< 3).map { words.element(boundBy: $0).label }
            // Each entry is one VoiceOver element: word, then pinyin, then meaning.
            for (label, parts) in zip(labels, [["银行", "yínháng", "bank"],
                                               ["行人", "xíngrén", "someone walking"],
                                               ["不行", "bùxíng", "won't do"]])
            {
                let positions = parts.map { label.range(of: $0)?.lowerBound }
                XCTAssertFalse(positions.contains(nil), label)
                XCTAssertEqual(positions.compactMap { $0 }, positions.compactMap { $0 }.sorted(), label)
            }
            // Lesson order, then section order: readings < words < sentence.
            let tops = (0 ..< 3).map { words.element(boundBy: $0).frame.minY }
            XCTAssertEqual(tops, tops.sorted())
            XCTAssertLessThan(app.staticTexts["Other readings"].frame.maxY, app.staticTexts["Common words"].frame.minY)
            let sentence = app.descendants(matching: .any)["exampleSentence"]
            XCTAssertLessThan(words.element(boundBy: 2).frame.maxY, sentence.frame.minY)
            XCTAssertTrue(sentence.label.contains("行吗？") && sentence.label.contains("Is that okay?"))
        }
    }

    @MainActor
    func testLessonWithoutExamplesHidesTheirSections() {
        for fromHistory in [false, true] {
            let app = launch(fromHistory: fromHistory, lessons: Self.lessonWithoutExamples)
            defer { app.terminate() }
            XCTAssertTrue(app.buttons["Listen to xíng"].waitForExistence(timeout: 5))
            XCTAssertFalse(app.staticTexts["Common words"].exists)
            XCTAssertFalse(app.staticTexts["Example sentence"].exists)
        }
    }

    @MainActor
    func testLargestTextWrapsInsideTheScreen() {
        let app = launch(fromHistory: false, lessons: Self.lessonWithExamples, contentSize: "UICTContentSizeCategoryAccessibilityXXXL")
        defer { app.terminate() }
        let window = app.windows.firstMatch.frame
        let pinyin = app.staticTexts["xíng"]
        let listen = app.buttons["Listen to xíng"]
        XCTAssertTrue(listen.waitForExistence(timeout: 5))
        // At accessibility sizes the button sits below the pinyin, not beside it.
        XCTAssertGreaterThanOrEqual(listen.frame.minY, pinyin.frame.maxY)
        XCTAssertGreaterThanOrEqual(listen.frame.height, 44)
        let longWord = app.descendants(matching: .any).matching(identifier: "commonWord").element(boundBy: 1)
        XCTAssertLessThanOrEqual(longWord.frame.maxX, window.maxX)
        // The meaning wraps onto more lines instead of being cut to one: the
        // long entry is much taller than the one-word-meaning entry above it.
        let shortWord = app.descendants(matching: .any).matching(identifier: "commonWord").element(boundBy: 0)
        XCTAssertGreaterThan(longWord.frame.height, shortWord.frame.height * 1.5)
    }

    @MainActor
    func testLandscapeShowsWritingBesideTheDetails() {
        XCUIDevice.shared.orientation = .portrait
        let app = launch(fromHistory: false, lessons: Self.lessonWithExamples)
        defer {
            app.terminate()
            XCUIDevice.shared.orientation = .portrait
        }
        let canvas = app.descendants(matching: .any)["strokeCanvas"].firstMatch
        let listen = app.buttons["Listen to xíng"]
        XCTAssertTrue(listen.waitForExistence(timeout: 5))
        XCTAssertLessThan(canvas.frame.maxY, listen.frame.minY, "Portrait stacks the details under the writing")

        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(listen.waitForExistence(timeout: 5))
        let words = app.descendants(matching: .any).matching(identifier: "commonWord")
        XCTAssertGreaterThanOrEqual(listen.frame.minX, canvas.frame.maxX, "Landscape puts the details right of the writing")
        XCTAssertGreaterThanOrEqual(words.element(boundBy: 0).frame.minX, canvas.frame.maxX)
        XCTAssertEqual(words.count, 3)
    }

    @MainActor
    func testWidgetLinkReturnsToToday() throws {
        let app = launch(fromHistory: true)
        defer { app.terminate() }
        XCTAssertTrue(app.tabBars.buttons["History"].isSelected)
        try app.open(XCTUnwrap(URL(string: "meirihanzi://today")))
        XCTAssertTrue(app.navigationBars.buttons["Settings"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.tabBars.buttons["Today"].isSelected)
        app.tabBars.buttons["History"].tap()
        XCTAssertTrue(app.navigationBars["Last 30 days"].waitForExistence(timeout: 5), "History is back at its list")
    }

    @MainActor
    private func launch(fromHistory: Bool, lessons: String? = nil, contentSize: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["UITEST_HANZI_ONLY"] = "1"
        let calendar = Calendar(identifier: .gregorian)
        let lesson = calendar.date(from: Self.lessonDate)!
        // History opens yesterday's lesson.
        let date = calendar.date(byAdding: .day, value: fromHistory ? 1 : 0, to: lesson)!
        app.launchEnvironment["UITEST_LESSON_TIME"] = String(date.timeIntervalSince1970)
        app.launchEnvironment["UITEST_LESSONS"] = lessons
        if let contentSize { app.launchArguments += ["-UIPreferredContentSizeCategoryName", contentSize] }
        app.launch()
        if fromHistory {
            app.tabBars.buttons["History"].tap()
            let yesterday = app.buttons.matching(identifier: "historyDay").element(boundBy: 1)
            XCTAssertTrue(yesterday.waitForExistence(timeout: 5))
            yesterday.tap()
        }
        return app
    }
}
