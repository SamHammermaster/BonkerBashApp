import XCTest

final class BonkerBashUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testHomeAndMatchShell() throws {
        let app = XCUIApplication()
        app.launch()

        let play = app.buttons["playNowButton"]
        XCTAssertTrue(play.waitForExistence(timeout: 5))
        play.tap()

        let home = app.buttons["matchHomeButton"]
        XCTAssertTrue(home.waitForExistence(timeout: 5))
        home.tap()

        XCTAssertTrue(play.waitForExistence(timeout: 5))
    }
}
