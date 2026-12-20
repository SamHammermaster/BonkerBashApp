import XCTest
@testable import BonkerBash

final class ArenaLayoutTests: XCTestCase {
    func testPortraitBoardFitsNineBySixteen() {
        let layout = ArenaLayout.fitting(sceneSize: CGSize(width: 390, height: 844))
        XCTAssertEqual(layout.columns, 9)
        XCTAssertEqual(layout.rows, 16)
        XCTAssertGreaterThan(layout.tileSize, 16)
        XCTAssertGreaterThan(layout.boardSize.width, 200)
        XCTAssertGreaterThan(layout.boardSize.height, 280)
    }

    func testRowZeroIsTopOfBoard() {
        let layout = ArenaLayout.fitting(sceneSize: CGSize(width: 390, height: 844))
        let top = layout.tileCenter(GridCoord(col: 4, row: 0))
        let bottom = layout.tileCenter(GridCoord(col: 4, row: 15))
        XCTAssertLessThan(top.y, bottom.y)
    }

    func testDioramaPerspectiveNarrowsFarEdge() {
        let layout = ArenaLayout.fitting(sceneSize: CGSize(width: 390, height: 844))
        let farLeft = layout.scenePoint(col: 0, row: 0)
        let farRight = layout.scenePoint(col: 9, row: 0)
        let nearLeft = layout.scenePoint(col: 0, row: 16)
        let nearRight = layout.scenePoint(col: 9, row: 16)
        XCTAssertLessThan(farRight.x - farLeft.x, nearRight.x - nearLeft.x)
        XCTAssertEqual(ArenaProjection.cameraPitchDegrees, 47, accuracy: 0.1)
        XCTAssertGreaterThanOrEqual(ArenaWorld.cameraPitchDegrees, 45)
        XCTAssertLessThanOrEqual(ArenaWorld.cameraPitchDegrees, 55)
    }

    func testHitTestingRoundTripsTileCenters() {
        let layout = ArenaLayout.fitting(sceneSize: CGSize(width: 390, height: 844))
        let zone = GridCoord(col: 1, row: 14)
        let hit = layout.hitDeployZone(layout.tileCenter(zone), zones: [zone])
        XCTAssertEqual(hit, zone)
        let miss = layout.gridCoord(from: CGPoint(x: 2, y: 2))
        XCTAssertNil(miss)
    }

    func testUnprojectRoundTripsProjectedCenters() {
        let projection = ArenaProjection.fitting(viewSize: CGSize(width: 390, height: 844))
        let projected = projection.project(col: 4.5, row: 12.5)
        let back = projection.unproject(screenX: projected.x, screenY: projected.y)
        XCTAssertEqual(back.col, 4.5, accuracy: 0.08)
        XCTAssertEqual(back.row, 12.5, accuracy: 0.08)
    }
}
