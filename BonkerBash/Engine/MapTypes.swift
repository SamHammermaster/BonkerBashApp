import Foundation

nonisolated enum ArenaSide: String, Codable, Hashable, Sendable {
    case blue, red
}

nonisolated enum HalfOpenness: String, Codable, Hashable, Sendable {
    case open, balanced, maze
}

nonisolated enum MapArchetypeId: String, Codable, Hashable, Sendable {
    case openCourtyard = "open-courtyard"
    case twinBastions = "twin-bastions"
    case bunkerFlanks = "bunker-flanks"
    case centerBulwark = "center-bulwark"
    case switchbackCorridors = "switchback-corridors"
    case canyonChokes = "canyon-chokes"
}

nonisolated enum TileKind: String, Codable, Hashable, Sendable {
    case ground, wall
}

nonisolated struct GridCoord: Equatable, Hashable, Sendable {
    var col: Int
    var row: Int
}

nonisolated struct MapCell: Equatable, Sendable {
    var col: Int
    var row: Int
    var kind: TileKind
    var elevation: Int
    var walkable: Bool
    var blocksLos: Bool
    var isConnectorGate: Bool
    var isDeployZone: Bool
}

nonisolated struct HalfMapMetrics: Equatable, Sendable {
    var totalTiles: Int
    var walkableTiles: Int
    var wallTiles: Int
    var walkablePercent: Int
    var wallPercent: Int
    var shortestMidlineSteps: Int
}

nonisolated struct MapHalf: Equatable, Sendable {
    var id: String
    var seed: String
    var side: ArenaSide
    var openness: HalfOpenness
    var archetype: MapArchetypeId
    var displayName: String
    var tagline: String
    var width: Int
    var height: Int
    /// Row index of the midline seam edge in this half (0 for Blue, height-1 for Red).
    var seamRow: Int
    var connectorGateCols: [Int]
    var deployZones: [GridCoord]
    var cells: [[MapCell]]
    var metrics: HalfMapMetrics
}

nonisolated struct StitchedCell: Equatable, Sendable {
    var col: Int
    var row: Int
    var kind: TileKind
    var elevation: Int
    var walkable: Bool
    var blocksLos: Bool
    var isConnectorGate: Bool
    var isDeployZone: Bool
    var side: ArenaSide
    var localRow: Int

    init(from cell: MapCell, row: Int, localRow: Int, side: ArenaSide) {
        self.col = cell.col
        self.row = row
        self.kind = cell.kind
        self.elevation = cell.elevation
        self.walkable = cell.walkable
        self.blocksLos = cell.blocksLos
        self.isConnectorGate = cell.isConnectorGate
        self.isDeployZone = cell.isDeployZone
        self.side = side
        self.localRow = localRow
    }
}

nonisolated struct VerifiedLaneRoute: Equatable, Sendable {
    var gateCol: Int
    var fromDeploy: GridCoord
    var toDeploy: GridCoord
    var path: [GridCoord]
}

nonisolated struct StitchedValidationResult: Equatable, Sendable {
    var valid: Bool
    var errors: [String]
    var reachableGates: [Int]
    var blueDeployReachableCount: Int
    var redDeployReachableCount: Int
}

nonisolated struct StitchedArena: Equatable, Sendable {
    var id: String
    var blueHalf: MapHalf
    var redHalf: MapHalf
    var width: Int
    var height: Int
    /// Horizontal seam between row (seamSplitRow - 1) [Red] and row (seamSplitRow) [Blue].
    var seamSplitRow: Int
    var connectorGateCols: [Int]
    var blueDeployZones: [GridCoord]
    var redDeployZones: [GridCoord]
    var cells: [[StitchedCell]]
    var verifiedRoutes: [VerifiedLaneRoute]
    var validation: StitchedValidationResult
}

nonisolated enum MapDraftPhase: String, Sendable {
    case selecting, revealed
}

nonisolated struct MapDraftState: Equatable, Sendable {
    var matchSeed: String
    var phase: MapDraftPhase
    var blueOptions: [MapHalf]
    var redOptions: [MapHalf]
    var selectedBlueIndex: Int?
    var opponentPickedRedIndex: Int
    var stitchedArena: StitchedArena?
}

nonisolated enum MapDraftPublicView: Equatable, Sendable {
    case selecting(matchSeed: String, blueOptions: [MapHalf], opponentOptionCount: Int, opponentHidden: Bool)
    case revealed(matchSeed: String, selectedBlueIndex: Int, stitchedArena: StitchedArena, opponentHidden: Bool)
}

nonisolated struct ArenaPoint: Equatable, Sendable {
    var col: Double
    var row: Double
}
