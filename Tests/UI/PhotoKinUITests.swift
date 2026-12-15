import XCTest

final class PhotoKinUITests: XCTestCase {
    @MainActor
    func testColdLaunchTabsAndAbout() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.navigationBars["Clean"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Inspired by Nicu"].exists)

        for tab in ["Subjects", "Aesthetics", "Explore", "Settings"] {
            let button = app.tabBars.buttons[tab]
            XCTAssertTrue(button.exists, "Missing tab: \(tab)")
            button.tap()
            XCTAssertTrue(app.navigationBars[tab].waitForExistence(timeout: 5))

            if tab == "Explore" {
                XCTAssertTrue(app.staticTexts["Mountain illustration"].exists)
            }
        }

        app.staticTexts["About"].tap()
        XCTAssertTrue(app.navigationBars["About"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Inspired by Nicu"].exists)
    }
}
