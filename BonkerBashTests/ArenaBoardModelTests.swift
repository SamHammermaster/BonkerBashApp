import XCTest
@testable import BonkerBash

@MainActor
final class ArenaBoardModelTests: XCTestCase {
    func testTapPlaceShowsDefaultPath() {
        let board = ArenaBoardModel(matchSeed: "vertical-arena-demo")
        let zone = try! XCTUnwrap(board.availableBlueZones.first)
        board.selectBonker(try! XCTUnwrap(board.deployHand.first))
        board.tapDeployZone(zone)
        let preview = try! XCTUnwrap(board.draftPreview)
        XCTAssertGreaterThanOrEqual(preview.routedPath.count, 2)
        XCTAssertEqual(preview.deployZone, zone)
    }

    func testTapWithoutCardDoesNotPreview() {
        let board = ArenaBoardModel(matchSeed: "vertical-arena-demo")
        let zone = try! XCTUnwrap(board.availableBlueZones.first)
        XCTAssertEqual(board.deployHand.count, 3)
        XCTAssertNil(board.selectedBonkerId)
        board.tapDeployZone(zone)
        XCTAssertNil(board.draftPreview)
        XCTAssertNil(board.draftZone)
    }

    func testDragBendKeepsDrawablePath() {
        let board = ArenaBoardModel(matchSeed: "vertical-arena-demo")
        let zone = try! XCTUnwrap(board.availableBlueZones.first)
        board.selectBonker(try! XCTUnwrap(board.deployHand.first))
        board.tapDeployZone(zone)
        let start = PathSmoothing.tileCenter(zone)
        board.beginPathDrag(at: start)
        board.continuePathDrag(at: ArenaPoint(col: start.col + 1.4, row: max(0.6, start.row - 2.2)))
        board.continuePathDrag(at: ArenaPoint(col: start.col - 0.8, row: max(0.6, start.row - 3.4)))
        board.endPathDrag()
        let preview = try! XCTUnwrap(board.draftPreview)
        XCTAssertGreaterThanOrEqual(preview.routedPath.count, 2)
        XCTAssertGreaterThan(preview.pathLengthTiles, 0.75)
    }

    func testSceneDragCoordinatesKeepForwardPath() {
        let board = ArenaBoardModel(matchSeed: "vertical-arena-demo")
        let zone = try! XCTUnwrap(board.availableBlueZones.first(where: { $0.col == 4 }) ?? board.availableBlueZones.first)
        board.selectBonker(try! XCTUnwrap(board.deployHand.first))
        board.tapDeployZone(zone)
        let layout = ArenaLayout.fitting(sceneSize: CGSize(width: 402, height: 874))
        let start = layout.tileCenter(zone)
        let end = CGPoint(x: start.x - 70, y: start.y - 160)
        board.beginPathDrag(at: layout.arenaPoint(from: start))
        board.continuePathDrag(at: layout.arenaPoint(from: CGPoint(x: start.x - 30, y: start.y - 80)))
        board.continuePathDrag(at: layout.arenaPoint(from: end))
        board.endPathDrag()
        let preview = try! XCTUnwrap(board.draftPreview)
        XCTAssertGreaterThanOrEqual(preview.routedPath.count, 2)
        XCTAssertGreaterThan(preview.pathLengthTiles, 1.5)
        let tip = try! XCTUnwrap(preview.routedPath.last)
        XCTAssertLessThan(tip.row, Double(zone.row) + 0.5)
    }

    func testBackwardJitterDoesNotCollapseDraggedPath() {
        let board = ArenaBoardModel(matchSeed: "vertical-arena-demo")
        let zone = GridCoord(col: 4, row: 11)
        board.selectBonker(try! XCTUnwrap(board.deployHand.first))
        board.tapDeployZone(zone)
        board.beginPathDrag(at: ArenaPoint(col: 4.5, row: 12.1))
        board.continuePathDrag(at: ArenaPoint(col: 4.4, row: 10.6))
        board.continuePathDrag(at: ArenaPoint(col: 3.2, row: 9.0))
        board.continuePathDrag(at: ArenaPoint(col: 2.3, row: 7.6))
        board.endPathDrag()
        let preview = try! XCTUnwrap(board.draftPreview)
        XCTAssertGreaterThan(preview.pathLengthTiles, 1.5)
        let tip = try! XCTUnwrap(preview.routedPath.last)
        XCTAssertLessThan(tip.row, 11.0)
    }

    func testRecordedUiDragStrokeSmoothsForward() {
        let board = ArenaBoardModel(matchSeed: "vertical-arena-demo")
        let zone = GridCoord(col: 4, row: 11)
        XCTAssertTrue(board.availableBlueZones.contains(where: { $0.col == 4 && $0.row == 11 }))
        board.selectBonker(try! XCTUnwrap(board.deployHand.first))
        board.tapDeployZone(zone)
        board.beginPathDrag(at: ArenaPoint(col: 4.5, row: 11.5))
        board.continuePathDrag(at: ArenaPoint(col: 3.8, row: 10.4))
        board.continuePathDrag(at: ArenaPoint(col: 3.1, row: 9.2))
        board.continuePathDrag(at: ArenaPoint(col: 2.3, row: 7.8))
        board.endPathDrag()
        let preview = try! XCTUnwrap(board.draftPreview)
        XCTAssertGreaterThan(preview.pathLengthTiles, 1.5)
        XCTAssertGreaterThanOrEqual(preview.routedPath.count, 2)
    }

    func testConfirmRevealsEnemyPath() {
        let board = ArenaBoardModel(matchSeed: "vertical-arena-demo")
        let zone = try! XCTUnwrap(board.availableBlueZones.first)
        board.selectBonker(try! XCTUnwrap(board.deployHand.first))
        board.tapDeployZone(zone)
        XCTAssertTrue(board.confirmDraft())
        let red = board.deployment.deployedSquads.first(where: { $0.side == .red })
        XCTAssertNotNil(red)
        XCTAssertTrue(board.shouldDrawPath(for: red!))
        XCTAssertTrue(board.visibleSquads.contains(where: { $0.side == .red }))
    }
}
