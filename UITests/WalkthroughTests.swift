import XCTest

/// Walks through every screen and saves a picture of each.
final class WalkthroughTests: XCTestCase {
    private let app = XCUIApplication()
    private func shot(_ name: String) {
        Thread.sleep(forTimeInterval: 1)
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/planner-shots/\(name).png"))
    }
    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "missing \(element)", file: file, line: line)
        element.tap()
    }
    override func setUp() { continueAfterFailure = false; XCUIDevice.shared.orientation = .portrait }

    func testScreens() {
        app.launchArguments = ["-demo"]
        app.launch()
        shot("01-board")
        tap(app.buttons["Move Design the first face to Testing"])
        tap(app.buttons["column-Testing"])
        XCTAssertTrue(app.staticTexts["Design the first face"].waitForExistence(timeout: 5))
        tap(app.buttons["pick-Work"])
        tap(app.buttons["column-Doing"])
        XCTAssertTrue(app.staticTexts["Write part one"].waitForExistence(timeout: 5))
        shot("02-board-work")
        tap(app.buttons["pick-Personal"])
        tap(app.staticTexts["Build the list screen"])
        shot("03-card")
        tap(app.buttons["Cancel"])
        tap(app.buttons["tab-Next up"])
        shot("04-next-up")
        tap(app.buttons["tab-Projects"])
        shot("05-projects")
        tap(app.staticTexts["Shop finder"])
        shot("06-project")
        tap(app.buttons["send"])
        shot("07-send")
        tap(app.buttons["send-now"])
        Thread.sleep(forTimeInterval: 2)
        shot("08-share-sheet")
    }

    func testAddsAProjectAndAnIdea() {
        app.launchArguments = ["-empty"]
        app.launch()
        tap(app.buttons["tab-Projects"])
        shot("10-empty")
        tap(app.buttons["new-project"])
        tap(app.textFields["project-name"])
        app.typeText("Kite")
        shot("11-new-project")
        tap(app.buttons["Save"])
        let task = app.textFields["new-task"]
        tap(task)
        app.typeText("Buy string\n")
        XCTAssertTrue(app.staticTexts["Buy string"].waitForExistence(timeout: 5))
        tap(app.navigationBars.buttons.element(boundBy: 0))
        tap(app.buttons["add"])
        Thread.sleep(forTimeInterval: 1)
        app.typeText("Paint it red")
        tap(app.buttons["chip-Kite"])
        shot("12-idea")
        tap(app.buttons["save-idea"])
        tap(app.buttons["tab-Board"])
        tap(app.buttons["column-Ideas"])
        XCTAssertTrue(app.staticTexts["Paint it red"].waitForExistence(timeout: 5))
        shot("13-ideas")
    }

    func testReply() {
        app.launchArguments = ["-demo"]
        app.launch()
        tap(app.buttons["tab-Projects"])
        tap(app.staticTexts["Shop finder"])
        tap(app.buttons["send"])
        let add = app.buttons["add-reply"]
        if !add.waitForExistence(timeout: 5) || !add.isHittable { app.swipeUp() }
        tap(add)
        let box = app.descendants(matching: .any)["reply"].firstMatch
        tap(box)
        app.typeText("TASK (Doing): Add sorting\nNOTE: Sort by price first")
        shot("14-reply")
        tap(app.buttons["apply-reply"])
        tap(app.buttons["Done"])
        XCTAssertTrue(app.staticTexts["Add sorting"].waitForExistence(timeout: 5))
    }

    func testPastesAScreenshot() {
        UIPasteboard.general.image = UIGraphicsImageRenderer(size: CGSize(width: 300, height: 600)).image {
            UIColor.systemIndigo.setFill(); $0.fill(CGRect(x: 0, y: 0, width: 300, height: 600))
        }
        app.launchArguments = ["-demo"]
        app.launch()
        tap(app.buttons["tab-Projects"])
        tap(app.staticTexts["Garden shelf"])
        Thread.sleep(forTimeInterval: 2)
        shot("16-ready-to-paste")
        tap(app.buttons["Paste"].firstMatch)
        XCTAssertTrue(app.buttons["Screenshot 1"].waitForExistence(timeout: 10))
        shot("17-pasted")
        tap(app.buttons["Save note"])
        XCTAssertTrue(app.buttons["Open screenshot"].waitForExistence(timeout: 5))
        tap(app.buttons["Open screenshot"])
        shot("18-full-size")
        tap(app.buttons["Close"])
        tap(app.buttons["Make it a task"])
        XCTAssertTrue(app.staticTexts["Screenshot"].waitForExistence(timeout: 5))
    }

    func testDeskBoard() {
        app.launchArguments = ["-demo"]
        app.launch()
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(app.staticTexts["Testing"].waitForExistence(timeout: 10))
        shot("15-desk")
    }
}
