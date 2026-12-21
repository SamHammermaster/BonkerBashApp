import SceneKit
import simd

/// Engine grid → SceneKit world. +X is columns, +Z is rows (Blue / near camera), +Y is up.
nonisolated enum ArenaWorld {
    static let tile: Float = 1
    static let wallHeight: Float = 0.78
    static let islandThickness: Float = 1.35
    static let cameraPitchDegrees: Float = 47

    static func worldPosition(col: Double, row: Double, elev: Float = 0, columns: Int = MapConstants.mapWidth, rows: Int = MapConstants.stitchedHeight) -> SCNVector3 {
        SCNVector3(
            Float(col) - Float(columns) * 0.5,
            elev,
            Float(row) - Float(rows) * 0.5
        )
    }

    static func arenaPoint(from world: SCNVector3, columns: Int = MapConstants.mapWidth, rows: Int = MapConstants.stitchedHeight) -> ArenaPoint {
        ArenaPoint(
            col: Double(world.x) + Double(columns) * 0.5,
            row: Double(world.z) + Double(rows) * 0.5
        )
    }

    static func tileCenter(_ coord: GridCoord) -> SCNVector3 {
        worldPosition(col: Double(coord.col) + 0.5, row: Double(coord.row) + 0.5)
    }

    /// Far (Red / row 0) units shrink; near (Blue / last row) units stay full size.
    static func unitDepthScale(row: Double, rows: Int = MapConstants.stitchedHeight) -> Float {
        let maxRow = Double(max(rows - 1, 1))
        let t = Float(min(1, max(0, row / maxRow)))
        return 0.80 + t * 0.26
    }

    /// Ground shadows stay readable up close and fade toward the far edge.
    static func unitShadowOpacity(row: Double, rows: Int = MapConstants.stitchedHeight) -> CGFloat {
        let maxRow = Double(max(rows - 1, 1))
        let t = CGFloat(min(1, max(0, row / maxRow)))
        return 0.26 + t * 0.38
    }

    /// Nearer rows draw later so overlapping 2.5D sprites stack correctly.
    static func unitDrawOrder(row: Double) -> Int {
        100 + Int((row * 16).rounded())
    }
}
