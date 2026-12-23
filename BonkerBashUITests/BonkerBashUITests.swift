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

        let lockDeck = app.buttons["lockDeckButton"]
        XCTAssertTrue(lockDeck.waitForExistence(timeout: 5))
        lockDeck.tap()

        let lockArena = app.buttons["lockArenaButton"]
        XCTAssertTrue(lockArena.waitForExistence(timeout: 5))
        lockArena.tap()

        let home = app.buttons["matchHomeButton"]
        XCTAssertTrue(home.waitForExistence(timeout: 5))
        home.tap()

        XCTAssertTrue(play.waitForExistence(timeout: 5))
    }

    @MainActor
    func testCartoonArenaShowsWebMapAndSquads() throws {
        let app = XCUIApplication()
        app.launch()

        let play = app.buttons["playNowButton"]
        XCTAssertTrue(play.waitForExistence(timeout: 5))
        play.tap()

        let lockDeck = app.buttons["lockDeckButton"]
        XCTAssertTrue(lockDeck.waitForExistence(timeout: 5))
        lockDeck.tap()

        let lockArena = app.buttons["lockArenaButton"]
        XCTAssertTrue(lockArena.waitForExistence(timeout: 5))
        lockArena.tap()

        let hint = app.staticTexts["PICK A CARD  ·  SQUAD 1 OF 3"]
        XCTAssertTrue(hint.waitForExistence(timeout: 6))
        XCTAssertTrue(app.descendants(matching: .any)["arenaCartoonView"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.descendants(matching: .any)["deployHand"].waitForExistence(timeout: 3))
        let firstCard = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "deployCard-")).firstMatch
        if firstCard.waitForExistence(timeout: 3) {
            firstCard.tap()
        } else {
            let labeled = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "BRAWLER")).firstMatch
            XCTAssertTrue(labeled.waitForExistence(timeout: 2), "Expected a deploy card")
            labeled.tap()
        }
        XCTAssertTrue(app.staticTexts["TAP A RING  ·  SQUAD 1 OF 3"].waitForExistence(timeout: 3))
        attachScreenshot(named: "web-parity-open", app: app)

        let confirm = app.buttons["confirmDeployButton"]
        let preferredTiles = ["tile-4-14", "tile-1-14", "tile-7-14", "tile-4-13", "tile-1-13"]
        for name in preferredTiles {
            let tile = app.buttons[name].exists ? app.buttons[name] : app.otherElements[name]
            if tile.waitForExistence(timeout: 1) {
                tile.tap()
                if confirm.waitForExistence(timeout: 1.5) { break }
            }
        }
        XCTAssertTrue(confirm.waitForExistence(timeout: 2), "Expected a Blue deploy ring tap to open CONFIRM")
        attachScreenshot(named: "web-parity-squad-path", app: app)
        confirm.tap()
        sleep(1)
        attachScreenshot(named: "web-parity-confirmed", app: app)
    }

    @MainActor
    func testEscalationDraftSmoke() throws {
        let app = XCUIApplication()
        app.launchArguments.append("-bbEscalationSmoke")
        app.launch()

        let overlay = app.descendants(matching: .any)["escalationDraftOverlay"]
        XCTAssertTrue(overlay.waitForExistence(timeout: 25))

        if app.descendants(matching: .any)["escalationDeployPointPanel"].waitForExistence(timeout: 1) {
            app.buttons["escalationDeployPoint-1"].tap()
        }

        let cardVisible = app.staticTexts["UPGRADE CYCLE"].waitForExistence(timeout: 5)
            || app.descendants(matching: .any)["escalationReadyPanel"].exists
            || app.buttons["escalationFightButton"].exists
        XCTAssertTrue(cardVisible)
        let offer = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "escalationOffer-")).firstMatch
        if offer.waitForExistence(timeout: 2) {
            offer.tap()
            XCTAssertTrue(app.buttons["escalationConfirmOfferButton"].waitForExistence(timeout: 2))
        }
        attachScreenshot(named: "escalation-draft", app: app)
    }

    @MainActor
    private func attachScreenshot(named name: String, app: XCUIApplication) {
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        _ = app
    }
}
