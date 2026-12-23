import CoreGraphics
import Foundation

nonisolated struct ArenaScreenPoint: Equatable, Sendable {
    var x: CGFloat
    var y: CGFloat
}

/// General's Diorama projection, matching web `src/scene/arenaProjection.ts`.
/// Screen Y grows downward (UIKit). Row 0 is the far/Red edge; higher rows sit closer to Blue.
nonisolated struct ArenaProjection: Equatable, Sendable {
    var totalCols: Int
    var rows: Int
    var viewWidth: CGFloat
    var viewHeight: CGFloat
    var boardTop: CGFloat
    var boardHeight: CGFloat
    var baseWidth: CGFloat
    var topScale: CGFloat
    var elevUnit: CGFloat

    /// Camera pitch from horizontal, in the required 45–55° General's Diorama band.
    static let cameraPitchDegrees: CGFloat = 47

    static func fitting(
        viewSize: CGSize,
        columns: Int = MapConstants.mapWidth,
        rows: Int = MapConstants.stitchedHeight
    ) -> ArenaProjection {
        let viewWidth = max(1, viewSize.width)
        let viewHeight = max(1, viewSize.height)
        let compact = viewWidth < 700

        // Match web `createProjection` (topScale 0.85). Portrait canvases keep the
        // same math, then scale the board so the 9×16 stitch fills the arena band.
        let maxBaseWidth = viewWidth * (compact ? 0.98 : 0.90)
        let idealTileW = (viewHeight * (compact ? 0.58 : 0.54)) / CGFloat(rows)
        let desiredWidth = (CGFloat(columns) + 1.05) * idealTileW * (compact ? 1.34 : 1.24)
        let baseWidth = min(
            maxBaseWidth,
            max(viewWidth * (compact ? 0.90 : 0.70), desiredWidth)
        )

        let boardHeight = min(
            viewHeight * (compact ? 0.86 : 0.62),
            (baseWidth / CGFloat(max(columns, 6))) * CGFloat(rows) * (compact ? 0.94 : 0.80)
        )
        let boardTop = (viewHeight - boardHeight) * (compact ? 0.10 : 0.28)
        let elevUnit = min(compact ? 20 : 26, (baseWidth / (CGFloat(columns) + 1.1)) * 0.46)

        return ArenaProjection(
            totalCols: columns,
            rows: rows,
            viewWidth: viewWidth,
            viewHeight: viewHeight,
            boardTop: boardTop,
            boardHeight: boardHeight,
            baseWidth: baseWidth,
            topScale: 0.85,
            elevUnit: elevUnit
        )
    }

    func project(col: Double, row: Double, elev: Double = 0) -> ArenaScreenPoint {
        let v = row / Double(rows)
        let scale = Double(topScale) + (1 - Double(topScale)) * v
        let wAtV = Double(baseWidth) * scale
        let cx = Double(viewWidth) * 0.5
        let u = col / Double(totalCols) - 0.5
        let x = cx + u * wAtV
        let yNorm = 0.91 * v + 0.09 * v * v
        let y = Double(boardTop) + Double(boardHeight) * yNorm - elev * Double(elevUnit) * scale
        return ArenaScreenPoint(x: CGFloat(x), y: CGFloat(y))
    }

    func perspectiveScale(atRow row: Double) -> CGFloat {
        let v = max(0, min(1, row / Double(rows)))
        return topScale + (1 - topScale) * CGFloat(v)
    }

    func unproject(screenX: CGFloat, screenY: CGFloat) -> ArenaPoint {
        let raw = unprojectUnclamped(screenX: screenX, screenY: screenY)
        return ArenaPoint(
            col: max(0.05, min(Double(totalCols) - 0.05, raw.col)),
            row: max(0.05, min(Double(rows) - 0.05, raw.row))
        )
    }

    func unprojectUnclamped(screenX: CGFloat, screenY: CGFloat) -> ArenaPoint {
        let yNormRaw = (screenY - boardTop) / boardHeight
        let yNorm = max(-0.08, min(1.08, yNormRaw))
        let disc = max(0, 0.91 * 0.91 + 4 * 0.09 * Double(yNorm))
        let v = max(0, min(1, (-0.91 + sqrt(disc)) / (2 * 0.09)))
        let scale = Double(topScale) + (1 - Double(topScale)) * v
        let wAtV = Double(baseWidth) * scale
        let cx = Double(viewWidth) * 0.5
        let u = (Double(screenX) - cx) / max(wAtV, 0.0001)
        return ArenaPoint(
            col: (u + 0.5) * Double(totalCols),
            row: v * Double(rows)
        )
    }
}
