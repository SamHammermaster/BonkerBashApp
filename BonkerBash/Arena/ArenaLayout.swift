import CoreGraphics
import Foundation

/// Portrait 9×16 board mapping. Row 0 is the top of the screen (Red); row 15 is the bottom (Blue).
nonisolated struct ArenaLayout: Equatable, Sendable {
    var tileSize: CGFloat
    var origin: CGPoint
    var columns: Int
    var rows: Int

    var boardSize: CGSize {
        CGSize(width: CGFloat(columns) * tileSize, height: CGFloat(rows) * tileSize)
    }

    var boardRect: CGRect {
        CGRect(origin: origin, size: boardSize)
    }

    static func fitting(
        sceneSize: CGSize,
        columns: Int = MapConstants.mapWidth,
        rows: Int = MapConstants.stitchedHeight,
        topInset: CGFloat = 136,
        bottomInset: CGFloat = 108,
        sideInset: CGFloat = 18
    ) -> ArenaLayout {
        let usableWidth = max(1, sceneSize.width - sideInset * 2)
        let usableHeight = max(1, sceneSize.height - topInset - bottomInset)
        let tile = min(usableWidth / CGFloat(columns), usableHeight / CGFloat(rows))
        let boardWidth = tile * CGFloat(columns)
        let boardHeight = tile * CGFloat(rows)
        let origin = CGPoint(
            x: (sceneSize.width - boardWidth) / 2,
            y: bottomInset + (usableHeight - boardHeight) / 2
        )
        return ArenaLayout(tileSize: tile, origin: origin, columns: columns, rows: rows)
    }

    /// Scene point for a continuous arena coordinate. `(col, row)` uses engine space.
    func scenePoint(col: Double, row: Double) -> CGPoint {
        CGPoint(
            x: origin.x + CGFloat(col) * tileSize,
            y: origin.y + CGFloat(Double(rows) - row) * tileSize
        )
    }

    func scenePoint(_ point: ArenaPoint) -> CGPoint {
        scenePoint(col: point.col, row: point.row)
    }

    func tileCenter(_ coord: GridCoord) -> CGPoint {
        scenePoint(col: Double(coord.col) + 0.5, row: Double(coord.row) + 0.5)
    }

    func tileRect(col: Int, row: Int) -> CGRect {
        let topLeft = scenePoint(col: Double(col), row: Double(row))
        return CGRect(
            x: topLeft.x,
            y: topLeft.y - tileSize,
            width: tileSize,
            height: tileSize
        )
    }

    func arenaPoint(from scenePoint: CGPoint) -> ArenaPoint {
        ArenaPoint(
            col: Double((scenePoint.x - origin.x) / tileSize),
            row: Double(rows) - Double((scenePoint.y - origin.y) / tileSize)
        )
    }

    func gridCoord(from scenePoint: CGPoint) -> GridCoord? {
        let point = arenaPoint(from: scenePoint)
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
            if distance <= tileSize * (0.55 + slop) {
                if best == nil || distance < best!.1 {
                    best = (zone, distance)
                }
            }
        }
        return best?.0
    }
}
