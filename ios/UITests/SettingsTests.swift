import XCTest

final class SettingsTests: XCTestCase {
    /// March 14, 2027 shows 行 in Everyday Chinese and 下 in HSK 1;
    /// March 13 shows 疆 and 睡.
    private static let lessonTime = DateComponents(year: 2027, month: 3, day: 14, hour: 12)

    @MainActor
    override func setUp() async throws {
        try await super.setUp()
        continueAfterFailure = false
        resetSettings()
        addTeardownBlock { @MainActor in self.resetSettings() }
    }

    @MainActor
    func testCollectionChangesTodayHistoryAndPersists() {
        let app = launch()
        let canvas = app.descendants(matching: .any)["strokeCanvas"].firstMatch
        XCTAssertTrue(canvas.waitForExistence(timeout: 5))
        XCTAssertEqual(canvas.label, "行")

        openSettings(in: app)
        XCTAssertTrue(app.buttons["Everyday Chinese"].isSelected, "Everyday Chinese is the default")
        app.buttons["HSK 1"].tap()
        app.buttons["Done"].tap()

        XCTAssertEqual(canvas.label, "下")
        XCTAssertEqual(strokeCounter(in: app).label, "Stroke 3 of 3", "Today must redraw the new character")
        app.tabBars.buttons["History"].tap()
        XCTAssertTrue(app.cells.element(boundBy: 0).staticTexts["下"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.cells.element(boundBy: 1).staticTexts["睡"].exists)
        app.terminate()

        let relaunched = launch()
        let again = relaunched.descendants(matching: .any)["strokeCanvas"].firstMatch
        XCTAssertTrue(again.waitForExistence(timeout: 5))
        XCTAssertEqual(again.label, "下", "The collection must persist across launches")
        openSettings(in: relaunched)
        relaunched.buttons["Everyday Chinese"].tap()
        relaunched.buttons["Done"].tap()
        XCTAssertEqual(again.label, "行", "Returning to Everyday Chinese restores its lesson")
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
        XCTAssertTrue(app.buttons["System"].isSelected)
        app.buttons["Dark"].tap()
        XCTAssertTrue(try isDark(app), "The open Settings sheet must follow the new appearance")
        app.buttons["Done"].tap()
        XCTAssertTrue(try isDark(app))
        app.terminate()

        let relaunched = launch()
        XCTAssertTrue(try isDark(relaunched), "Appearance must persist across launches")
        openSettings(in: relaunched)
        relaunched.buttons["System"].tap()
        XCTAssertFalse(try isDark(relaunched), "The open Settings sheet must follow System too")
        relaunched.buttons["Done"].tap()
        XCTAssertFalse(try isDark(relaunched), "System must take effect without a relaunch")
    }

    @MainActor
    func testCreditsLicensesAboutAndPrivacyLiveInSettings() {
        let app = launch()
        XCTAssertTrue(app.navigationBars.buttons["Settings"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.navigationBars.buttons["Licenses"].exists, "Today no longer shows the Licenses button")

        openSettings(in: app)
        reveal(app.buttons["Credits and licenses"], in: app)
        app.buttons["Credits and licenses"].tap()
        // Older iOS versions report links and offscreen rows as other element types.
        for label in ["Make Me a Hanzi", "Share data and license", "CC-CEDICT", "Share words and license"] {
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
    private func launch(environment: [String: String] = [:]) -> XCUIApplication {
        let app = XCUIApplication()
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
