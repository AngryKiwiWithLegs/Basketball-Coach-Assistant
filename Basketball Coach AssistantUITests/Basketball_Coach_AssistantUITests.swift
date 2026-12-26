import XCTest

/// Draws and rehearses plays through the real interface.
/// Elements are found by identifier, so the flows run in either language.
final class Basketball_Coach_AssistantUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    // MARK: Flows

    @MainActor
    func testDrawRehearseAndReopen() {
        launch(language: "zh-Hans", dark: false)
        shot("list")
        tap("newPlay")
        app.buttons["五对五"].firstMatch.tap()
        XCTAssertTrue(element("offense-1").waitForExistence(timeout: 10))
        shot("new-play")

        // Place: a player follows the finger.
        let before = element("offense-2").frame.midX
        drag("offense-2", dx: 40, dy: 30)
        XCTAssertEqual(element("offense-2").frame.midX, before + 40, accuracy: 8)
        tap("undo")
        XCTAssertEqual(element("offense-2").frame.midX, before, accuracy: 2)

        // Drive, then kick to the corner.
        choose(tool: 1)
        drag("offense-1", dx: 60, dy: -90)
        XCTAssertTrue(element("delete-run").waitForExistence(timeout: 5))
        choose(tool: 3)
        element("offense-5").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        shot("drive-and-kick")

        // The receiver has the ball in the next step.
        tap("addStep")
        choose(tool: 1)
        drag("offense-5", dx: -60, dy: 20)
        shot("step-2")
        tap("rehearse")
        XCTAssertTrue(element("playPause").waitForExistence(timeout: 5))
        shot("rehearsing")
        tap("backToDrawing")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.terminate()
        app.launchArguments.removeAll { $0 == "-resetPlays" }
        app.launch()
        tap("play-战术 1")
        XCTAssertTrue(element("step-2").waitForExistence(timeout: 10))
    }

    @MainActor
    func testSpeedChangesWhoGetsThereFirst() {
        launch(language: "en", dark: true)
        tap("play-pickAndRoll")
        shot("pick-and-roll")
        tap("rehearse")
        // Once it has run, every pause is on a fixed moment.
        wait(for: "playPause", label: "Play", timeout: 15)
        shot("rehearsal-end")
        let time = app.sliders["time"]
        time.adjust(toNormalizedSliderPosition: 0.97)
        XCTAssertTrue(element("arrival-defense-5").waitForExistence(timeout: 5))
        let before = seconds("arrival-defense-5")
        element("defense-5").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.sliders["speed"].waitForExistence(timeout: 5))
        app.sliders["speed"].adjust(toNormalizedSliderPosition: 0)
        XCTAssertGreaterThan(seconds("arrival-defense-5"), before * 1.8)
        shot("slow-defender")
    }

    @MainActor
    func testLandscape() {
        XCUIDevice.shared.orientation = .landscapeLeft
        launch(language: "zh-Hans", dark: false)
        shot("landscape-list")
        tap("play-pickAndRoll")
        XCTAssertTrue(element("offense-1").waitForExistence(timeout: 10))
        element("offense-5").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        shot("landscape-editor")
        tap("rehearse")
        wait(for: "playPause", label: "播放", timeout: 15)
        shot("landscape-rehearsal")
    }

    @MainActor
    func testSettingsSwitchLanguageAndAppearance() {
        launch(language: "zh-Hans", dark: false)
        tap("settings")
        shot("settings-zh")
        tap("language")
        app.buttons["English"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        tap("appearance")
        shot("settings-menu")
        app.buttons["Dark"].firstMatch.tap()
        shot("settings-en-dark")
        tap("legend")
        shot("legend-dark")
        // The list behind the sheet has a navigation bar with a Settings button too.
        app.navigationBars["Reading the Court"].buttons.firstMatch.tap()
        tap("about")
        XCTAssertTrue(element("version").waitForExistence(timeout: 5))
        shot("about-dark")
    }

    // MARK: Helpers

    private func launch(language: String, dark: Bool) {
        app = XCUIApplication()
        app.launchArguments = ["-resetPlays", "-AppleLanguages", "(\(language))", "-units", "metres"]
        if dark { app.launchArguments += ["-appearance", "dark"] }
        app.launch()
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    private func tap(_ identifier: String) {
        let element = element(identifier)
        XCTAssertTrue(element.waitForExistence(timeout: 10), "\(identifier) is missing")
        element.tap()
    }

    private func choose(tool index: Int) {
        let control = app.segmentedControls["tool"]
        XCTAssertTrue(control.waitForExistence(timeout: 5))
        control.buttons.element(boundBy: index).tap()
    }

    private func drag(_ identifier: String, dx: CGFloat, dy: CGFloat) {
        let start = element(identifier).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: dx, dy: dy)),
                    withVelocity: .slow, thenHoldForDuration: 0.1)
    }

    private func wait(for identifier: String, label: String, timeout: TimeInterval) {
        let predicate = NSPredicate(format: "label == %@", label)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element(identifier))
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: timeout), .completed)
    }

    private func seconds(_ identifier: String) -> Double {
        Double(element(identifier).label.split(separator: " ").first ?? "") ?? 0
    }

    private func shot(_ name: String) {
        sleep(1)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
