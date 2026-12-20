import XCTest
@testable import BonkerBash

final class ArenaLayoutTests: XCTestCase {
    func testPortraitBoardFitsNineBySixteen() {
        let layout = ArenaLayout.fitting(sceneSize: CGSize(width: 390, height: 844))
        XCTAssertEqual(layout.columns, 9)
        XCTAssertEqual(layout.rows, 16)
        XCTAssertGreaterThan(layout.tileSize, 16)
        XCTAssertEqual(layout.boardSize.width, layout.tileSize * 9, accuracy: 0.01)
        XCTAssertEqual(layout.boardSize.height, layout.tileSize * 16, accuracy: 0.01)
    }

    func testRowZeroIsTopOfBoard() {
        let layout = ArenaLayout.fitting(sceneSize: CGSize(width: 390, height: 844))
        let top = layout.tileCenter(GridCoord(col: 4, row: 0))
        let bottom = layout.tileCenter(GridCoord(col: 4, row: 15))
        XCTAssertGreaterThan(top.y, bottom.y)
    }

    func testHitTestingRoundTripsTileCenters() {
        let layout = ArenaLayout.fitting(sceneSize: CGSize(width: 390, height: 844))
        let zone = GridCoord(col: 1, row: 14)
        let hit = layout.hitDeployZone(layout.tileCenter(zone), zones: [zone])
        XCTAssertEqual(hit, zone)
        let miss = layout.gridCoord(from: CGPoint(x: 2, y: 2))
        XCTAssertNil(miss)
    }
}
