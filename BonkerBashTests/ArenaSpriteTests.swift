import SceneKit
import XCTest
@testable import BonkerBash

final class ArenaSpriteTests: XCTestCase {
    func testBundledBonkerPngsCropToCharacterArt() {
        for id in BonkerId.allCases {
            let image = BonkerSpriteArt.image(for: id)
            XCTAssertGreaterThan(image.size.width, 32, "\(id) sprite width")
            XCTAssertGreaterThan(image.size.height, 32, "\(id) sprite height")
            let rawName = BonkerRoster.definition(for: id).name
            let raw = try! XCTUnwrap(ArenaAssets.image(named: rawName))
            XCTAssertLessThanOrEqual(image.size.width, raw.size.width)
            XCTAssertLessThanOrEqual(image.size.height, raw.size.height)
        }
    }

    func testFarUnitsAreSmallerAndShadowsFade() {
        XCTAssertLessThan(ArenaWorld.unitDepthScale(row: 1), ArenaWorld.unitDepthScale(row: 14))
        XCTAssertLessThan(ArenaWorld.unitShadowOpacity(row: 1), ArenaWorld.unitShadowOpacity(row: 14))
        XCTAssertGreaterThan(ArenaWorld.unitDrawOrder(row: 14), ArenaWorld.unitDrawOrder(row: 1))
    }

    func testSpriteNodeUsesPngBillboardAndTeamShadow() {
        let blue = BonkerSpriteNode(bonkerId: .grumple, side: .blue, scale: 1.1)
        XCTAssertTrue(blue.usesBillboardSprite)
        XCTAssertEqual(blue.spriteImage.size, BonkerSpriteArt.image(for: .grumple).size)
        XCTAssertNotNil(blue.childNode(withName: "ground-shadow", recursively: false))
        XCTAssertNotNil(blue.childNode(withName: "sprite-grumple", recursively: true))

        blue.applyFieldDepth(row: 14)
        let nearScale = blue.scale.x
        let nearShadow = blue.shadowOpacity
        blue.applyFieldDepth(row: 1)
        XCTAssertLessThan(blue.scale.x, nearScale)
        XCTAssertLessThan(blue.shadowOpacity, nearShadow)

        let red = BonkerSpriteNode(bonkerId: .plonker, side: .red, scale: 1)
        XCTAssertTrue(red.usesBillboardSprite)
        XCTAssertNotEqual(ArenaPalette.teamShadow(.blue), ArenaPalette.teamShadow(.red))
    }
}
