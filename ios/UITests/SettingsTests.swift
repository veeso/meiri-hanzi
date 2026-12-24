// SPDX-License-Identifier: MPL-2.0

import XCTest

final class SettingsTests: XCTestCase {
    /// March 14, 2027 shows 行 in Everyday Chinese, 下 in HSK 1 and 走 (HSK 2)
    /// in HSK 1 + HSK 2; March 13 shows 疆, 睡 and 外 (HSK 1).
    private static let lessonTime = DateComponents(year: 2027, month: 3, day: 14, hour: 12)

    @MainActor
    override func setUp() async throws {
        try await super.setUp()
        continueAfterFailure = false
        resetSettings()
        addTeardownBlock { @MainActor in self.resetSettings() }
    }

    @MainActor
    func testCollectionsMixInTodayHistoryAndPersist() {
        let app = launch()
        let canvas = app.descendants(matching: .any)["strokeCanvas"].firstMatch
        let source = app.descendants(matching: .any)["lessonCollection"].firstMatch
        XCTAssertTrue(canvas.waitForExistence(timeout: 5))
        XCTAssertEqual(canvas.label, "行")
        XCTAssertEqual(source.label, "Everyday Chinese")

        openSettings(in: app)
        XCTAssertTrue(app.buttons["Everyday Chinese"].isSelected, "Everyday Chinese is the default")
        app.buttons["HSK 1"].tap()
        app.buttons["Everyday Chinese"].tap()
        XCTAssertTrue(app.buttons["HSK 1"].isSelected)
        XCTAssertFalse(app.buttons["Everyday Chinese"].isSelected)
        app.buttons["HSK 1"].tap()
        XCTAssertTrue(app.buttons["HSK 1"].isSelected, "The last selected collection stays selected")
        app.buttons["Done"].tap()
        XCTAssertEqual(canvas.label, "下")
        XCTAssertEqual(strokeCounter(in: app).label, "Stroke 3 of 3", "Today must redraw the new character")
        XCTAssertEqual(source.label, "HSK 1")

        openSettings(in: app)
        app.buttons["HSK 2"].tap()
        app.buttons["Done"].tap()
        XCTAssertEqual(canvas.label, "走")
        XCTAssertEqual(source.label, "HSK 2")
        app.tabBars.buttons["History"].tap()
        let cells = app.buttons.matching(identifier: "historyDay")
        XCTAssertTrue(cells.element(boundBy: 0).waitForExistence(timeout: 5))
        XCTAssertTrue(cells.element(boundBy: 0).label.hasSuffix("走"))
        XCTAssertTrue(cells.element(boundBy: 1).label.hasSuffix("外"))
        app.terminate()

        let relaunched = launch()
        let again = relaunched.descendants(matching: .any)["strokeCanvas"].firstMatch
        XCTAssertTrue(again.waitForExistence(timeout: 5))
        XCTAssertEqual(again.label, "走", "The selection must persist across launches")
        openSettings(in: relaunched)
        XCTAssertTrue(relaunched.buttons["HSK 1"].isSelected)
        XCTAssertTrue(relaunched.buttons["HSK 2"].isSelected)
        relaunched.buttons["Everyday Chinese"].tap()
        relaunched.buttons["HSK 1"].tap()
        relaunched.buttons["HSK 2"].tap()
        relaunched.buttons["Done"].tap()
        XCTAssertEqual(again.label, "行", "Returning to Everyday Chinese restores its lesson")
    }

    @MainActor
    func testDailyWordsFollowTheSwitch() {
        let app = launch(hanziOnly: false)
        let title = app.staticTexts["wordSpelling"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(title.label, "打滚")
        let tabs = app.tabBars.buttons
        tabs["History"].tap()
        let cells = app.buttons.matching(identifier: "historyDay")
        XCTAssertTrue(cells.element(boundBy: 0).label.hasSuffix("打滚"))
        XCTAssertTrue(cells.element(boundBy: 1).label.hasSuffix("福"))
        cells.element(boundBy: 0).tap()
        let card = app.buttons["openWordCharacter"]
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        card.swipeLeft()
        XCTAssertEqual(card.label, "Open 滚")
        // A swipe past the last character stays on the word instead of turning to the day before.
        card.swipeLeft()
        XCTAssertEqual(card.label, "Open 滚")
        XCTAssertEqual(title.label, "打滚")
        app.buttons["Previous day"].tap()
        let canvas = app.descendants(matching: .any)["strokeCanvas"].firstMatch
        XCTAssertTrue(canvas.waitForExistence(timeout: 5))
        XCTAssertEqual(canvas.label, "福")
        tabs["Today"].tap()
        openSettings(in: app)
        let key = "Include words in daily lessons"
        let toggle = app.switches[key]
        for _ in 0 ..< 4 where !toggle.isHittable {
            app.swipeUp()
        }
        XCTAssertEqual(toggle.value as? String, "1")
        toggle.switches.firstMatch.tap()
        app.buttons["Done"].tap()
        XCTAssertEqual(canvas.label, "行")
        tabs["History"].tap()
        XCTAssertEqual(canvas.label, "疆")
        tabs["Today"].tap()
        openSettings(in: app)
        XCTAssertTrue(app.buttons["Everyday Chinese"].isSelected)
        app.buttons["HSK 1"].tap()
        app.buttons["Everyday Chinese"].tap()
        app.buttons["Done"].tap()
        app.terminate()
        let again = launch(hanziOnly: false)
        openSettings(in: again)
        XCTAssertTrue(again.buttons["HSK 1"].isSelected)
        let saved = again.switches[key]
        for _ in 0 ..< 4 where !saved.isHittable {
            again.swipeUp()
        }
        XCTAssertEqual(saved.value as? String, "0")
        saved.switches.firstMatch.tap()
        again.buttons["Done"].tap()
        XCTAssertEqual(again.staticTexts["wordSpelling"].label, "学生")
    }

    @MainActor
    func testPlaybackDefaultsToNormalWithoutAutoplayAndSaves() {
        let app = launch()
        openSettings(in: app)
        XCTAssertTrue(app.buttons["Normal"].isSelected)
        let autoplay = app.switches["Play strokes automatically"]
        XCTAssertEqual(autoplay.value as? String, "0")
        app.buttons["Slow"].tap()
        autoplay.switches.firstMatch.tap()
        app.buttons["Done"].tap()
        app.terminate()

        // 1.9 seconds at Slow (1.2 s per stroke) reaches stroke 2 of 行's 6.
        let timed = launch(environment: ["UITEST_STROKE_CLOCK_STEP": "1.9"])
        XCTAssertTrue(timed.buttons["Pause"].waitForExistence(timeout: 5), "Saved autoplay starts the lesson")
        timed.buttons["strokeTestTick"].tap()
        XCTAssertEqual(strokeCounter(in: timed).label, "Stroke 2 of 6")
    }

    @MainActor
    func testAppearanceFollowsTheSystemUntilChosen() throws {
        let app = launch()
        XCTAssertFalse(try isDark(app), "System appearance is light on the simulator")
        openSettings(in: app)
        reveal(app.buttons["System"], in: app)
        XCTAssertTrue(app.buttons["System"].isSelected)
        app.buttons["Dark"].tap()
        XCTAssertTrue(try isDark(app), "The open Settings sheet must follow the new appearance")
        app.buttons["Done"].tap()
        XCTAssertTrue(try isDark(app))
        app.terminate()

        let relaunched = launch()
        XCTAssertTrue(try isDark(relaunched), "Appearance must persist across launches")
        openSettings(in: relaunched)
        reveal(relaunched.buttons["System"], in: relaunched)
        relaunched.buttons["System"].tap()
        XCTAssertFalse(try isDark(relaunched), "The open Settings sheet must follow System too")
        relaunched.buttons["Done"].tap()
        XCTAssertFalse(try isDark(relaunched), "System must take effect without a relaunch")
    }

    @MainActor
    func testDailyReminderAsksPermissionAndPersists() {
        let app = launch()
        openSettings(in: app)
        let reminder = app.switches["Daily reminder"]
        reveal(reminder, in: app)
        XCTAssertEqual(reminder.value as? String, "0", "Reminders are off by default")
        reminder.switches.firstMatch.tap()
        // iOS asks only once per installation.
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"]
        if allow.waitForExistence(timeout: 5) { allow.tap() }
        wait(for: [expectation(for: NSPredicate(format: "value == '1'"), evaluatedWith: reminder)], timeout: 5)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "settings-reminder-on"
        shot.lifetime = .keepAlways
        add(shot)
        app.buttons["Done"].tap()
        app.terminate()

        let relaunched = launch()
        openSettings(in: relaunched)
        let again = relaunched.switches["Daily reminder"]
        reveal(again, in: relaunched)
        XCTAssertEqual(again.value as? String, "1", "The reminder preference persists")
    }

    /// Needs a pristine installation: iOS asks only once, so the test is skipped after any earlier answer.
    @MainActor
    func testFirstLaunchAsksOnceAndAllowingTurnsTheReminderOn() throws {
        let app = launch(environment: ["UITEST_FIRST_RUN_REMINDER": "1"])
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"]
        try XCTSkipUnless(allow.waitForExistence(timeout: 5), "iOS already has an answer for this installation")
        allow.tap()
        openSettings(in: app)
        let reminder = app.switches["Daily reminder"]
        reveal(reminder, in: app)
        XCTAssertEqual(reminder.value as? String, "1", "Allowing notifications on the first launch turns the reminder on")
    }

    @MainActor
    func testCreditsLicensesAboutAndPrivacyLiveInSettings() {
        let app = launch()
        XCTAssertTrue(app.navigationBars.buttons["Settings"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.navigationBars.buttons["Licenses"].exists, "Today no longer shows the Licenses button")

        openSettings(in: app)
        reveal(app.buttons["Credits and licenses"], in: app)
        app.buttons["Credits and licenses"].tap()
        XCTAssertTrue(app.navigationBars["Credits and licenses"].waitForExistence(timeout: 5))
        let source = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Source code for version '")).firstMatch
        XCTAssertTrue(source.exists)
        // Older iOS versions report links and offscreen rows as other element types.
        for label in [
            "Mozilla Public License 2.0", "Unicode License v3", "ofou/hsk MIT license",
            "Make Me a Hanzi", "Share data and license", "CC-CEDICT", "Share lessons and license",
            "Share word lessons and license",
        ] {
            let element = app.descendants(matching: .any)[label].firstMatch
            reveal(element, in: app)
            XCTAssertTrue(element.exists, "\(label) is on the Credits and licenses page")
        }
        app.navigationBars["Credits and licenses"].buttons["Settings"].tap()

        app.buttons["About"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Version '")).firstMatch.waitForExistence(timeout: 5))
        app.navigationBars["About"].buttons["Settings"].tap()

        app.buttons["Privacy"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["Privacy policy"].firstMatch.waitForExistence(timeout: 5))
    }

    /// Average red channel of the whole window; the background dominates it.
    @MainActor
    private func isDark(_ app: XCUIApplication) throws -> Bool {
        let image = try XCTUnwrap(app.screenshot().image.cgImage)
        let context = try XCTUnwrap(CGContext(
            data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB)),
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        context.interpolationQuality = .medium
        context.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)[0] < 128
    }

    @MainActor
    private func launch(hanziOnly: Bool = true, environment: [String: String] = [:]) -> XCUIApplication {
        let app = XCUIApplication()
        if hanziOnly { app.launchEnvironment["UITEST_HANZI_ONLY"] = "1" }
        let time = Calendar(identifier: .gregorian).date(from: Self.lessonTime)!
        app.launchEnvironment["UITEST_LESSON_TIME"] = String(time.timeIntervalSince1970)
        app.launchEnvironment.merge(environment) { $1 }
        app.launch()
        return app
    }

    @MainActor
    private func openSettings(in app: XCUIApplication) {
        app.navigationBars.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
    }

    /// Settings is a long list; scroll until a lazily loaded row exists.
    @MainActor
    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0 ..< 25 where !element.exists {
            app.swipeUp(velocity: .fast)
        }
    }

    @MainActor
    private func resetSettings() {
        let app = XCUIApplication()
        app.launchEnvironment["UITEST_SETTINGS"] = "clear"
        app.launch()
        app.terminate()
    }

    @MainActor
    private func strokeCounter(in app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "Stroke [0-9]+ of [0-9]+")).firstMatch
    }
}
