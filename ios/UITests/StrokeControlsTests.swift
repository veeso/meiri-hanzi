// SPDX-License-Identifier: MPL-2.0

import XCTest

final class StrokeControlsTests: XCTestCase {
    // The bundled Everyday order assigns 行 to March 14, 2027 and 想 to October 31, 2027.
    private static let directionalLesson = DateComponents(year: 2027, month: 3, day: 14, hour: 12)
    private static let autoplayLesson = DateComponents(year: 2027, month: 10, day: 31, hour: 12)
    private static let drawingClockStep = 0.96
    private static let speedClockStep = 1.9

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    @MainActor
    func testTodayStrokeControls() throws {
        try exerciseControls(fromHistory: false)
    }

    @MainActor
    func testHistoryStrokeControls() throws {
        try exerciseControls(fromHistory: true)
    }

    @MainActor
    func testTodayPausesInBackground() throws {
        try assertBackgroundPauses(fromHistory: false)
    }

    @MainActor
    func testHistoryPausesInBackground() throws {
        try assertBackgroundPauses(fromHistory: true)
    }

    @MainActor
    func testSwitchingTabsPausesTheOpenLesson() throws {
        for fromHistory in [false, true] {
            let tab = fromHistory ? "History" : "Today"
            let otherTab = fromHistory ? "Today" : "History"
            let app = launchLesson(fromHistory: fromHistory, lessonDate: Self.directionalLesson)
            let canvas = app.descendants(matching: .any)["strokeCanvas"].firstMatch
            let complete = canvas.screenshot().pngRepresentation

            app.buttons["Replay stroke order"].tap()
            XCTAssertTrue(app.buttons["Pause"].exists)
            app.tabBars.buttons[otherTab].tap()
            XCTAssertTrue(app.tabBars.buttons[otherTab].isSelected)
            XCTAssertEqual(app.state, .runningForeground)
            app.tabBars.buttons[tab].tap()

            XCTAssertTrue(app.buttons["Play stroke order"].waitForExistence(timeout: 3), "\(tab) should return paused")
            let held = canvas.screenshot()
            XCTAssertNotEqual(held.pngRepresentation, complete)
            XCTAssertTrue(try pixels(in: held).contains(where: isRed), "\(tab) should retain the in-progress drawing")
            Thread.sleep(forTimeInterval: 1.4)
            XCTAssertEqual(canvas.screenshot().pngRepresentation, held.pngRepresentation, "\(tab) should hold until Play is tapped")
        }
    }

    @MainActor
    func testTodayDrawsFromStartToEnd() throws {
        try assertReplayInk(fromHistory: false, discrete: false)
    }

    @MainActor
    func testHistoryDrawsFromStartToEnd() throws {
        try assertReplayInk(fromHistory: true, discrete: false)
    }

    @MainActor
    func testTodayHonorsSavedAutoplayAndSpeed() {
        assertSavedAutoplay(fromHistory: false)
    }

    @MainActor
    func testHistoryHonorsSavedAutoplayAndSpeed() {
        assertSavedAutoplay(fromHistory: true)
    }

    @MainActor
    func testTodayHonorsSpeed() {
        assertPlaybackSpeeds(fromHistory: false)
    }

    @MainActor
    func testHistoryHonorsSpeed() {
        assertPlaybackSpeeds(fromHistory: true)
    }

    @MainActor
    func testReduceMotionSuppressesAutoplayAndReplaysInSteps() throws {
        for fromHistory in [false, true] {
            try assertReplayInk(fromHistory: fromHistory, discrete: true)
        }
    }

    @MainActor
    func testPracticePausesAndRestoresPlayback() {
        let app = launchLesson(fromHistory: false, lessonDate: Self.directionalLesson, clockStep: 0.6)
        let canvas = app.descendants(matching: .any)["strokeCanvas"].firstMatch
        app.buttons["Replay stroke order"].tap()
        app.buttons["strokeTestTick"].tap()
        let held = canvas.screenshot().pngRepresentation
        let entry = app.buttons["Practice writing"]
        XCTAssertTrue(entry.waitForExistence(timeout: 3))
        XCTAssertGreaterThanOrEqual(entry.frame.minY, app.buttons["Pause"].frame.maxY)
        entry.tap()
        let toggle = app.switches["Show guides"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 3))
        XCTAssertEqual(toggle.value as? String, "1")
        XCTAssertFalse(app.buttons["Pause"].exists)
        XCTAssertGreaterThanOrEqual(app.buttons["Restart"].frame.minY, toggle.frame.maxY)
        XCTAssertEqual(app.buttons["Restart"].frame.midY, app.buttons["Done"].frame.midY, accuracy: 2)
        app.buttons["strokeTestTick"].tap()
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["Play stroke order"].waitForExistence(timeout: 3))
        XCTAssertEqual(canvas.screenshot().pngRepresentation, held)
    }

    @MainActor
    func testHistoryDrawingStaysOnPageAndGuidesPreserveInk() {
        let app = launchLesson(fromHistory: true, lessonDate: Self.directionalLesson)
        let grid = app.descendants(matching: .any)["strokeCanvas"].firstMatch
        app.buttons["Practice writing"].tap()
        let count = app.staticTexts["practiceCount"]
        XCTAssertTrue(count.waitForExistence(timeout: 3))
        let frame = grid.frame
        func draw(_ x: CGFloat, _ y: CGFloat, _ u: CGFloat, _ v: CGFloat) {
            let a = grid.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y))
            let b = grid.coordinate(withNormalizedOffset: CGVector(dx: u, dy: v))
            a.press(forDuration: 0, thenDragTo: b, withVelocity: .fast, thenHoldForDuration: 0)
        }
        draw(0.9, 0.5, 0.1, 0.5)
        draw(0.5, 0.9, 0.5, 0.1)
        XCTAssertTrue(app.staticTexts["Sunday, March 14"].exists)
        XCTAssertEqual(grid.frame, frame)
        XCTAssertEqual(grid.label, "行")
        draw(0.35, 0.09, 0.16, 0.34)
        XCTAssertEqual(count.label, "1 of 6 strokes written")
        let guided = grid.screenshot().pngRepresentation
        let toggle = app.switches["Show guides"]
        toggle.tap()
        XCTAssertNotEqual(grid.screenshot().pngRepresentation, guided)
        XCTAssertEqual(count.label, "1 of 6 strokes written")
        draw(0.35, 0.29, 0.08, 0.62)
        XCTAssertEqual(count.label, "2 of 6 strokes written")
        app.buttons["Restart"].tap()
        XCTAssertEqual(count.label, "0 of 6 strokes written")
        XCTAssertEqual(toggle.value as? String, "0")
        app.buttons["Done"].tap()
        app.swipeLeft()
        XCTAssertTrue(app.staticTexts["Saturday, March 13"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["Practice writing"].exists)
    }

    @MainActor
    private func launchLesson(fromHistory: Bool, speed: String? = "slow", autoplay: Bool? = false, lessonDate: DateComponents? = nil, appearance: String? = nil, clockStep: Double? = nil, reduceMotion: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["UITEST_HANZI_ONLY"] = "1"
        // Date headings follow the simulator's region unless the test pins it.
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        if let speed { app.launchArguments += ["-strokeSpeed", speed] }
        if let autoplay { app.launchArguments += ["-strokeAutoPlay", autoplay ? "YES" : "NO"] }
        app.launchEnvironment["UITEST_APPEARANCE"] = appearance
        app.launchEnvironment["UITEST_STROKE_CLOCK_STEP"] = clockStep.map { String($0) }
        app.launchEnvironment["UITEST_REDUCE_MOTION"] = reduceMotion ? "1" : "0"
        if let lessonDate {
            let calendar = Calendar(identifier: .gregorian)
            let lesson = calendar.date(from: lessonDate)!
            // History opens yesterday's lesson.
            let date = calendar.date(byAdding: .day, value: fromHistory ? 1 : 0, to: lesson)!
            app.launchEnvironment["UITEST_LESSON_TIME"] = String(date.timeIntervalSince1970)
        }
        app.launch()
        if fromHistory {
            app.tabBars.buttons["History"].tap()
            let yesterday = app.buttons.matching(identifier: "historyDay").element(boundBy: 1)
            XCTAssertTrue(yesterday.waitForExistence(timeout: 5))
            yesterday.tap()
        }
        return app
    }

    @MainActor
    private func assertSavedAutoplay(fromHistory: Bool) {
        addTeardownBlock { @MainActor in
            self.runStrokePreferenceSetup("clear")
        }
        runStrokePreferenceSetup("seed")

        // Use the real clock and the longer 想 lesson so observing Pause does
        // not require catching a particular stroke during launch or navigation.
        let app = launchLesson(fromHistory: fromHistory, speed: nil, autoplay: nil, lessonDate: Self.autoplayLesson)
        XCTAssertTrue(app.buttons["Pause"].exists, "Saved autoplay should start the lesson without a tap")
        XCTAssertTrue(app.buttons["Replay stroke order"].waitForExistence(timeout: 25), "Autoplay should finish without a tap")
        XCTAssertEqual(strokeCounter(in: app).label, "Stroke 13 of 13")
        app.terminate()

        let timed = launchLesson(fromHistory: fromHistory, speed: nil, autoplay: nil, lessonDate: Self.directionalLesson, clockStep: Self.speedClockStep)
        XCTAssertTrue(timed.buttons["Pause"].exists)
        advanceClock(in: timed)
        XCTAssertEqual(strokeCounter(in: timed).label, "Stroke 2 of 6", "Saved autoplay should use Slow, not Normal or Fast")
        timed.terminate()
    }

    @MainActor
    private func runStrokePreferenceSetup(_ action: String) {
        let app = XCUIApplication()
        app.launchEnvironment["UITEST_STROKE_PREFERENCES"] = action
        app.launch()
        app.terminate()
    }

    @MainActor
    private func assertPlaybackSpeeds(fromHistory: Bool) {
        // Saved preference tests remove both keys in teardown. Omit the
        // process-local launch arguments here to exercise first launch.
        assertReplayProgress(fromHistory: fromHistory, speed: nil, expectedStroke: 3)
        assertReplayProgress(fromHistory: fromHistory, speed: "normal", expectedStroke: 3)
        assertReplayProgress(fromHistory: fromHistory, speed: "slow", expectedStroke: 2)
        assertReplayProgress(fromHistory: fromHistory, speed: "fast", expectedStroke: 4)
    }

    @MainActor
    private func assertReplayProgress(fromHistory: Bool, speed: String?, expectedStroke: Int) {
        let app = launchLesson(fromHistory: fromHistory, speed: speed, autoplay: speed == nil ? nil : false, lessonDate: Self.directionalLesson, clockStep: Self.speedClockStep)
        defer { app.terminate() }
        let replay = app.buttons["Replay stroke order"]
        XCTAssertTrue(replay.waitForExistence(timeout: 5), "The lesson should open fully drawn, without autoplay")
        XCTAssertFalse(app.buttons["Pause"].exists)
        XCTAssertEqual(strokeCounter(in: app).label, "Stroke 6 of 6")
        replay.tap()
        XCTAssertTrue(app.buttons["Pause"].exists)
        advanceClock(in: app)
        XCTAssertEqual(strokeCounter(in: app).label, "Stroke \(expectedStroke) of 6", "Progress after 1.9 seconds at \(speed ?? "the default speed")")
    }

    @MainActor
    private func strokeCount(in app: XCUIApplication) throws -> Int {
        let counter = strokeCounter(in: app)
        XCTAssertTrue(counter.waitForExistence(timeout: 5))
        return try XCTUnwrap(Int(counter.label.split(separator: " ").last ?? ""))
    }

    @MainActor
    private func strokeCounter(in app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "Stroke [0-9]+ of [0-9]+")).firstMatch
    }

    private struct ReferenceMedians: Decodable {
        let medians: [String: [[[Double]]]]
    }

    @MainActor
    private func assertReplayInk(fromHistory: Bool, discrete: Bool) throws {
        let app = launchLesson(fromHistory: fromHistory, autoplay: discrete, lessonDate: Self.directionalLesson, clockStep: Self.drawingClockStep, reduceMotion: discrete)
        defer { app.terminate() }
        let canvas = app.descendants(matching: .any)["strokeCanvas"].firstMatch
        let replay = app.buttons["Replay stroke order"]
        XCTAssertTrue(replay.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Pause"].exists)
        XCTAssertEqual(canvas.label, "行")

        // Use the raw reference, not the reveal code, to locate the first
        // stroke's entry and tip on either route.
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "strokes", withExtension: "json"))
        let reference = try JSONDecoder().decode(ReferenceMedians.self, from: Data(contentsOf: url))
        let median = try XCTUnwrap(reference.medians[canvas.label]?.first)
        let start = try XCTUnwrap(median.first), end = try XCTUnwrap(median.last)
        let rect = canvas.frame
        let screenWidth = app.frame.width
        let before = try canvasImage(in: rect, screenWidth: screenWidth)
        let background = try canvasBackground(in: before)
        XCTAssertTrue(try isInk(pixel(in: before, at: start), against: background))
        XCTAssertTrue(try isInk(pixel(in: before, at: end), against: background))

        replay.tap()
        func frame() throws -> CGImage {
            let image = try canvasImage(in: rect, screenWidth: screenWidth)
            // This point is outside every outline of 行, away from the grid.
            XCTAssertFalse(try isRed(pixel(in: image, at: [45, 700])), "Active ink must not spill outside the stroke")
            return image
        }
        let guides = try frame()
        XCTAssertTrue(try isGuide(pixel(in: guides, at: start), against: background))
        XCTAssertTrue(try isGuide(pixel(in: guides, at: end), against: background))

        // These ticks put the Slow pen at 80%, 60% and 40% of strokes 1, 2 and 3.
        advanceClock(in: app)
        let first = try frame()
        XCTAssertTrue(try isGuide(pixel(in: first, at: end), against: background), "The tip must not paint before the entry")
        if discrete {
            XCTAssertTrue(try isGuide(pixel(in: first, at: start), against: background), "Reduce Motion must not partially paint a stroke")
        } else {
            XCTAssertTrue(try isRed(pixel(in: first, at: start)), "Stroke 1 should paint its entry red while its tip is still faint")
        }

        advanceClock(in: app)
        let second = try frame()
        if discrete {
            XCTAssertTrue(try isRed(pixel(in: second, at: start)), "The whole first stroke should appear in one step")
            XCTAssertTrue(try isRed(pixel(in: second, at: end)), "The tip must paint at the same step as the entry")
            return
        }
        XCTAssertTrue(try isInk(pixel(in: second, at: start), against: background))
        XCTAssertTrue(try isInk(pixel(in: second, at: end), against: background), "Stroke 1 should later paint its tip as well")
        // These points lie inside only the second and third outlines of 行.
        let secondPoint: [Double] = [324, 514]
        let thirdPoint: [Double] = [285, 352]
        XCTAssertTrue(try isRed(pixel(in: second, at: secondPoint)), "Stroke 2 should turn red")
        XCTAssertTrue(try isGuide(pixel(in: second, at: thirdPoint), against: background), "Stroke 3 must remain a guide during stroke 2")

        advanceClock(in: app)
        let third = try frame()
        XCTAssertTrue(try isInk(pixel(in: third, at: secondPoint), against: background), "Stroke 2 must be finished during stroke 3")
        XCTAssertTrue(try isRed(pixel(in: third, at: thirdPoint)), "Stroke 3 should turn red after stroke 2 finishes")
    }

    @MainActor
    private func assertBackgroundPauses(fromHistory: Bool) throws {
        let app = launchLesson(fromHistory: fromHistory)
        let canvas = app.descendants(matching: .any)["strokeCanvas"].firstMatch
        let total = try strokeCount(in: app)
        let replay = app.buttons["Replay stroke order"]
        let complete = canvas.screenshot().pngRepresentation
        replay.tap()
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 5) || app.state == .runningBackgroundSuspended)
        // Stay away longer than the entire slow demonstration.
        Thread.sleep(forTimeInterval: Double(total) * 1.2)
        app.activate()
        let resume = app.buttons["Play stroke order"]
        XCTAssertTrue(resume.waitForExistence(timeout: 3), "Returning should leave playback paused, not complete")
        let held = canvas.screenshot()
        XCTAssertNotEqual(held.pngRepresentation, complete)
        XCTAssertTrue(try pixels(in: held).contains(where: isRed), "Returning should preserve the in-progress drawing")
        let paused = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        paused.name = "\(fromHistory ? "History" : "Today") paused after returning"
        paused.lifetime = .keepAlways
        add(paused)
        resume.tap()
        XCTAssertTrue(app.buttons["Pause"].exists)
        XCTAssertTrue(replay.waitForExistence(timeout: Double(total) * 1.2 + 3))
        XCTAssertEqual(canvas.screenshot().pngRepresentation, complete)
    }

    @MainActor
    private func exerciseControls(fromHistory: Bool) throws {
        for appearance in ["light", "dark"] {
            let app = launchLesson(fromHistory: fromHistory, lessonDate: Self.directionalLesson, appearance: appearance, clockStep: Self.drawingClockStep)
            defer { app.terminate() }
            try exerciseControls(in: app, dark: appearance == "dark")
        }
    }

    @MainActor
    private func exerciseControls(in app: XCUIApplication, dark: Bool) throws {
        let canvas = app.descendants(matching: .any)["strokeCanvas"].firstMatch
        let counter = strokeCounter(in: app)
        let previous = app.buttons["Previous stroke"]
        let next = app.buttons["Next stroke"]
        let replay = app.buttons["Replay stroke order"]
        let resume = app.buttons["Play stroke order"]

        XCTAssertTrue(replay.waitForExistence(timeout: 5))
        let total = try strokeCount(in: app)
        XCTAssertEqual(counter.label, "Stroke \(total) of \(total)")
        let completed = canvas.screenshot()
        let completeInk = completed.pngRepresentation
        let completedImage = try XCTUnwrap(completed.image.cgImage)
        let completedPixels = try pixels(in: completedImage)
        let background = try canvasBackground(in: completedImage)
        XCTAssertEqual(background < 128, dark, "The canvas must render in the requested appearance")
        XCTAssertFalse(completedPixels.contains(where: isRed))
        XCTAssertTrue(completedPixels.contains { isInk($0, against: background) }, "Completed strokes must contrast with the canvas")
        let appearance = XCTAttachment(screenshot: completed)
        appearance.name = dark ? "Completed canvas in dark mode" : "Completed canvas in light mode"
        appearance.lifetime = .keepAlways
        add(appearance)

        previous.tap()
        XCTAssertEqual(counter.label, "Stroke \(total - 1) of \(total)")
        let steppedPixels = try pixels(in: canvas.screenshot())
        XCTAssertEqual(steppedPixels.count, completedPixels.count)
        let strokePixels = zip(completedPixels, steppedPixels).filter { isInk($0.0, against: background) }.map(\.1)
        XCTAssertTrue(strokePixels.contains(where: isRed), "The active stroke should be red")
        XCTAssertTrue(strokePixels.contains { isGuide($0, against: background) }, "The final stroke should remain faint")
        if total > 2 {
            XCTAssertTrue(strokePixels.contains { isInk($0, against: background) }, "Earlier strokes should retain full ink contrast")
        }
        next.tap()
        XCTAssertEqual(counter.label, "Stroke \(total) of \(total)")
        XCTAssertEqual(canvas.screenshot().pngRepresentation, completeInk)

        try assertLiveStep(in: app, canvas: canvas, start: replay, forward: false, total: total)
        try assertLiveStep(in: app, canvas: canvas, start: resume, forward: true, total: total)
        try assertResumeKeepsPartialStroke(in: app, canvas: canvas, background: background, total: total)
    }

    @MainActor
    private func assertResumeKeepsPartialStroke(in app: XCUIApplication, canvas: XCUIElement, background: UInt8, total: Int) throws {
        let resume = app.buttons["Play stroke order"]
        let counter = strokeCounter(in: app)
        // After stepping forward once, use Previous to reset to the first guide.
        app.buttons["Previous stroke"].tap()
        XCTAssertEqual(counter.label, "Stroke 0 of \(total)")
        // Both points are inside the first outline of 行.
        let prefix: [Double] = [241, 620]
        let tip: [Double] = [156, 553]
        resume.tap()
        advanceClock(in: app)
        let partial = canvas.screenshot()
        app.buttons["Pause"].tap()
        XCTAssertTrue(resume.exists)
        let pausedCounter = "Stroke 1 of \(total)"
        XCTAssertEqual(counter.label, pausedCounter)
        let paused = canvas.screenshot()
        XCTAssertEqual(paused.pngRepresentation, partial.pngRepresentation, "Pause should hold the exact partial stroke")
        let pausedFrame = try XCTUnwrap(paused.image.cgImage)
        XCTAssertTrue(try isRed(pixel(in: pausedFrame, at: prefix)), "Pause must hold a painted prefix")
        XCTAssertTrue(try isGuide(pixel(in: pausedFrame, at: tip), against: background), "Pause must leave the tip unpainted")
        advanceClock(in: app)
        advanceClock(in: app)
        XCTAssertEqual(counter.label, pausedCounter)
        XCTAssertEqual(canvas.screenshot().pngRepresentation, paused.pngRepresentation)

        resume.tap()
        XCTAssertTrue(app.buttons["Pause"].exists)
        XCTAssertEqual(canvas.screenshot().pngRepresentation, paused.pngRepresentation, "Resume must preserve the already painted prefix")
        advanceClock(in: app)
        let resumed = try XCTUnwrap(canvas.screenshot().image.cgImage)
        XCTAssertTrue(try isInk(pixel(in: resumed, at: prefix), against: background))
        XCTAssertTrue(try isInk(pixel(in: resumed, at: tip), against: background), "Resume must extend the painted prefix to the tip in the remaining time")
    }

    @MainActor
    private func assertLiveStep(in app: XCUIApplication, canvas: XCUIElement, start: XCUIElement, forward: Bool, total: Int) throws {
        let button = app.buttons[forward ? "Next stroke" : "Previous stroke"]
        let rect = canvas.frame
        let screenWidth = app.frame.width
        let background = try canvasBackground(in: canvasImage(in: rect, screenWidth: screenWidth))
        // These points are inside the first outline of 行, near its entry and tip.
        let entry: [Double] = [334, 817]
        let tip: [Double] = [156, 553]
        start.tap()
        advanceClock(in: app)
        let frame = try canvasImage(in: rect, screenWidth: screenWidth)
        XCTAssertTrue(try isRed(pixel(in: frame, at: entry)), "The first stroke must be partially painted")
        XCTAssertTrue(try isGuide(pixel(in: frame, at: tip), against: background), "The first stroke must not have finished")
        button.tap()

        XCTAssertTrue(app.buttons["Play stroke order"].exists, "\(button) must pause live playback without a separate Pause tap")
        XCTAssertEqual(strokeCounter(in: app).label, "Stroke \(forward ? 1 : 0) of \(total)")
        let held = canvas.screenshot()
        let boundary = try XCTUnwrap(held.image.cgImage)
        for point in [entry, tip] {
            let ink = try pixel(in: boundary, at: point)
            XCTAssertTrue(forward ? isRed(ink) : isGuide(ink, against: background), "Stepping should snap to a whole stroke or its guide")
        }
        advanceClock(in: app)
        advanceClock(in: app)
        XCTAssertEqual(canvas.screenshot().pngRepresentation, held.pngRepresentation, "The drawing should hold at the step boundary")
    }

    @MainActor
    private func advanceClock(in app: XCUIApplication) {
        app.buttons["strokeTestTick"].tap()
    }

    private typealias Pixel = (red: UInt8, green: UInt8, blue: UInt8)

    private func pixels(in screenshot: XCUIScreenshot) throws -> [Pixel] {
        try pixels(in: XCTUnwrap(screenshot.image.cgImage))
    }

    private func canvasImage(in rect: CGRect, screenWidth: CGFloat) throws -> CGImage {
        let screen = try XCTUnwrap(XCUIScreen.main.screenshot().image.cgImage)
        let scale = CGFloat(screen.width) / screenWidth
        return try XCTUnwrap(screen.cropping(to: rect.applying(CGAffineTransform(scaleX: scale, y: scale)).integral))
    }

    private func pixel(in image: CGImage, at point: [Double]) throws -> Pixel {
        let x = Int(point[0] * Double(image.width) / 1024)
        let y = Int((900 - point[1]) * Double(image.height) / 1024)
        let sample = try XCTUnwrap(image.cropping(to: CGRect(x: x, y: y, width: 1, height: 1)))
        return try XCTUnwrap(pixels(in: sample).first)
    }

    private func canvasBackground(in image: CGImage) throws -> UInt8 {
        // Sample the unpainted margin, away from grid lines and the border.
        try pixel(in: image, at: [30, 850]).red
    }

    private func pixels(in image: CGImage) throws -> [Pixel] {
        let colorSpace = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try XCTUnwrap(CGContext(
            data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
            space: colorSpace, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let bytes = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
        return stride(from: 0, to: image.width * image.height * 4, by: 4).map { (bytes[$0], bytes[$0 + 1], bytes[$0 + 2]) }
    }

    private func isRed(_ pixel: Pixel) -> Bool {
        pixel.red > 170 && pixel.green < 85 && pixel.blue < 70
    }

    private func isInk(_ pixel: Pixel, against background: UInt8) -> Bool {
        abs(Int(pixel.red) - Int(background)) > 175 && !isRed(pixel)
    }

    private func isGuide(_ pixel: Pixel, against background: UInt8) -> Bool {
        (7 ... 85).contains(abs(Int(pixel.red) - Int(background))) && abs(Int(pixel.red) - Int(pixel.blue)) < 12
    }
}
