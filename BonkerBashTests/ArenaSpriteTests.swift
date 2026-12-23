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

    func testCombatUnitsOccupyWebLikeCellScale() {
        let layout = ArenaLayout.fitting(sceneSize: CGSize(width: 390, height: 520))
        let near = CartoonArenaUnits.combatSize(
            bonkerId: .grumple,
            visualScale: 1,
            tileSize: layout.tileSize,
            depth: layout.projection.perspectiveScale(atRow: 14)
        )
        let far = CartoonArenaUnits.combatSize(
            bonkerId: .grumple,
            visualScale: 1,
            tileSize: layout.tileSize,
            depth: layout.projection.perspectiveScale(atRow: 1)
        )
        XCTAssertGreaterThan(near, 16, "Near units should occupy a readable tile footprint")
        XCTAssertLessThan(near, layout.tileSize * 1.35, "Units should sit on a tile instead of covering neighbors")
        XCTAssertGreaterThan(near, far)
        XCTAssertGreaterThan(
            CartoonArenaUnits.combatSize(bonkerId: .plonker, visualScale: 1, tileSize: layout.tileSize, depth: 1),
            CartoonArenaUnits.combatSize(bonkerId: .bonklet, visualScale: 1, tileSize: layout.tileSize, depth: 1)
        )
    }

    func testTeamRingsStayDistinct() {
        XCTAssertNotEqual(ArenaPalette.teamRing(.blue), ArenaPalette.teamRing(.red))
        XCTAssertNotEqual(ArenaPalette.ground(.blue, tone: 0), ArenaPalette.ground(.red, tone: 0))
    }
}
