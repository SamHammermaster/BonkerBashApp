import CoreGraphics
import Foundation

/// Portrait 9×16 board mapping using the General's Diorama projection.
/// Row 0 is the far/top of the screen (Red); row 15 is the near/bottom (Blue).
/// Screen Y grows downward.
nonisolated struct ArenaLayout: Equatable, Sendable {
    var projection: ArenaProjection
    var columns: Int
    var rows: Int

    var tileSize: CGFloat {
        projection.baseWidth / CGFloat(max(columns, 1))
    }

    var origin: CGPoint {
        CGPoint(
            x: (projection.viewWidth - projection.baseWidth) / 2,
            y: projection.boardTop
        )
    }

    var boardSize: CGSize {
        CGSize(width: projection.baseWidth, height: projection.boardHeight)
    }

    var boardRect: CGRect {
        CGRect(origin: origin, size: boardSize)
    }

    static func fitting(
        sceneSize: CGSize,
        columns: Int = MapConstants.mapWidth,
        rows: Int = MapConstants.stitchedHeight,
        topInset: CGFloat = 58,
        bottomInset: CGFloat = 36,
        sideInset: CGFloat = 8
    ) -> ArenaLayout {
        _ = sideInset
        let projection = ArenaProjection.fitting(
            viewSize: sceneSize,
            columns: columns,
            rows: rows,
            topInset: topInset,
            bottomInset: bottomInset
        )
        return ArenaLayout(projection: projection, columns: columns, rows: rows)
    }

    /// Scene point for a continuous arena coordinate. `(col, row)` uses engine space.
    func scenePoint(col: Double, row: Double) -> CGPoint {
        let point = projection.project(col: col, row: row)
        return CGPoint(x: point.x, y: point.y)
    }

    func scenePoint(_ point: ArenaPoint) -> CGPoint {
        scenePoint(col: point.col, row: point.row)
    }

    func tileCenter(_ coord: GridCoord) -> CGPoint {
        scenePoint(col: Double(coord.col) + 0.5, row: Double(coord.row) + 0.5)
    }

    func tileRect(col: Int, row: Int) -> CGRect {
        let tl = scenePoint(col: Double(col), row: Double(row))
        let tr = scenePoint(col: Double(col + 1), row: Double(row))
        let br = scenePoint(col: Double(col + 1), row: Double(row + 1))
        let bl = scenePoint(col: Double(col), row: Double(row + 1))
        let minX = min(tl.x, tr.x, br.x, bl.x)
        let maxX = max(tl.x, tr.x, br.x, bl.x)
        let minY = min(tl.y, tr.y, br.y, bl.y)
        let maxY = max(tl.y, tr.y, br.y, bl.y)
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    func arenaPoint(from scenePoint: CGPoint) -> ArenaPoint {
        projection.unproject(screenX: scenePoint.x, screenY: scenePoint.y)
    }

    func gridCoord(from scenePoint: CGPoint) -> GridCoord? {
        let point = projection.unprojectUnclamped(screenX: scenePoint.x, screenY: scenePoint.y)
        let col = Int(floor(point.col))
        let row = Int(floor(point.row))
        guard col >= 0, col < columns, row >= 0, row < rows else { return nil }
        return GridCoord(col: col, row: row)
    }

    func hitDeployZone(_ scenePoint: CGPoint, zones: [GridCoord], slop: CGFloat = 0.7) -> GridCoord? {
        if let coord = gridCoord(from: scenePoint),
           let match = zones.first(where: { $0.col == coord.col && $0.row == coord.row }) {
            return match
        }
        var best: (GridCoord, CGFloat)?
        for zone in zones {
            let center = tileCenter(zone)
            let distance = hypot(center.x - scenePoint.x, center.y - scenePoint.y)
            let radius = tileSize * projection.perspectiveScale(atRow: Double(zone.row) + 0.5) * (0.55 + slop)
            if distance <= radius {
                if best == nil || distance < best!.1 {
                    best = (zone, distance)
                }
            }
        }
        return best?.0
    }
}
