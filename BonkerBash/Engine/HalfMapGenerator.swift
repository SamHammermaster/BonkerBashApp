import Foundation

nonisolated struct GenerateHalfMapOptions {
    var seed: String
    var side: ArenaSide
    var openness: HalfOpenness
    var archetype: MapArchetypeId? = nil
    var id: String? = nil
}

nonisolated enum HalfMapGenerator {
    static func generate(_ options: GenerateHalfMapOptions) -> MapHalf {
        let landscape = LandscapeHalfMapGenerator.generate(options)
        return PortraitMapRotation.rotateHalf(landscape)
    }
}

// MARK: - Landscape generation (web 8×9), then rotated to portrait 9×8.

private nonisolated struct LandscapeCell {
    var col: Int
    var row: Int
    var kind: TileKind
    var elevation: Int
    var walkable: Bool
    var blocksLos: Bool
    var isConnectorGate: Bool
    var isDeployZone: Bool
}

nonisolated extension LandscapeCell: WalkableCellLike {}

private nonisolated struct LandscapeHalf {
    var id: String
    var seed: String
    var side: ArenaSide
    var openness: HalfOpenness
    var archetype: MapArchetypeId
    var displayName: String
    var tagline: String
    var width: Int
    var height: Int
    var seamCol: Int
    var connectorGateRows: [Int]
    var deployZones: [GridCoord]
    var cells: [[LandscapeCell]]
}

private nonisolated enum LandscapeHalfMapGenerator {
    static let connectorGateRows = MapConstants.connectorGateCols
    static let halfWidth = MapConstants.landscapeHalfWidth
    static let mapHeight = MapConstants.landscapeMapHeight

    static func generate(_ options: GenerateHalfMapOptions) -> LandscapeHalf {
        var rng = SeededRng(seed: "\(options.seed)|\(options.side.rawValue)|\(options.openness.rawValue)")
        let width = halfWidth
        let localSeamCol = width - 1

        let archetype = options.archetype ?? rng.pick(MapConstants.archetypesByOpenness[options.openness]!)
        let archetypeInfo = MapConstants.archetypes[archetype]!

        var grid = createEmptyGrid(width: width, height: mapHeight)
        let localDeployZones = buildDeployZonesLocal(width: width, rng: &rng)
        let protectedKeys = buildProtectedSet(deployZones: localDeployZones, seamCol: localSeamCol)

        for row in connectorGateRows {
            grid[row][localSeamCol].isConnectorGate = true
        }
        for dz in localDeployZones {
            grid[dz.row][dz.col].isDeployZone = true
        }

        sculptArchetypeWalls(grid: &grid, archetype: archetype, openness: options.openness, protectedKeys: protectedKeys, deployZones: localDeployZones, rng: &rng)
        sculptAdditionalWallBlocks(grid: &grid, openness: options.openness, protectedKeys: protectedKeys, deployZones: localDeployZones, rng: &rng)

        let mirrored = mirrorGridHorizontally(localGrid: grid, localDeployZones: localDeployZones, side: options.side)
        let verification = analyzeLandscapeConnectivity(grid: mirrored.cells, deployZones: mirrored.deployZones, seamCol: mirrored.seamCol)
        if !verification {
            fatalError("Generated half-map \"\(options.seed)\" (\(options.side.rawValue)) failed connectivity verification")
        }

        return LandscapeHalf(
            id: options.id ?? "\(options.side.rawValue)-\(options.openness.rawValue)-\(archetype.rawValue)-\(options.seed)",
            seed: options.seed,
            side: options.side,
            openness: options.openness,
            archetype: archetype,
            displayName: archetypeInfo.name,
            tagline: archetypeInfo.tagline,
            width: width,
            height: mapHeight,
            seamCol: mirrored.seamCol,
            connectorGateRows: connectorGateRows,
            deployZones: mirrored.deployZones,
            cells: mirrored.cells
        )
    }

    private static func setCellKind(_ cell: inout LandscapeCell, _ kind: TileKind) {
        if kind == .wall {
            cell.kind = .wall
            cell.elevation = 1
            cell.walkable = false
            cell.blocksLos = true
        } else {
            cell.kind = .ground
            cell.elevation = 0
            cell.walkable = true
            cell.blocksLos = false
        }
    }

    private static func createEmptyGrid(width: Int, height: Int) -> [[LandscapeCell]] {
        (0..<height).map { row in
            (0..<width).map { col in
                LandscapeCell(col: col, row: row, kind: .ground, elevation: 0, walkable: true, blocksLos: false, isConnectorGate: false, isDeployZone: false)
            }
        }
    }

    private static func buildDeployZonesLocal(width: Int, rng: inout SeededRng) -> [GridCoord] {
        let backCol = 1
        let forwardCol = min(width - 3, max(3, rng.pick([3, 4])))
        let forwardRow = rng.pick([2, 4, 6])
        return [
            GridCoord(col: backCol, row: 1),
            GridCoord(col: backCol, row: 4),
            GridCoord(col: backCol, row: 7),
            GridCoord(col: forwardCol, row: forwardRow),
        ]
    }

    private static func buildProtectedSet(deployZones: [GridCoord], seamCol: Int) -> Set<String> {
        var protectedKeys = Set<String>()
        for row in connectorGateRows {
            protectedKeys.insert(Pathfinding.coordKey(seamCol, row))
            if seamCol - 1 >= 0 {
                protectedKeys.insert(Pathfinding.coordKey(seamCol - 1, row))
            }
        }
        for dz in deployZones {
            protectedKeys.insert(Pathfinding.coordKey(dz.col, dz.row))
            if dz.row + 1 < mapHeight {
                protectedKeys.insert(Pathfinding.coordKey(dz.col, dz.row + 1))
            }
        }
        protectedKeys.insert(Pathfinding.coordKey(0, 4))
        return protectedKeys
    }

    private static func createsThickBlob(_ grid: [[LandscapeCell]], col: Int, row: Int) -> Bool {
        let offsets = [(0, 0), (-1, 0), (0, -1), (-1, -1)]
        for (dc, dr) in offsets {
            let c0 = col + dc
            let r0 = row + dr
            if grid[safe: r0]?[safe: c0]?.kind == .wall,
               grid[safe: r0]?[safe: c0 + 1]?.kind == .wall,
               grid[safe: r0 + 1]?[safe: c0]?.kind == .wall,
               grid[safe: r0 + 1]?[safe: c0 + 1]?.kind == .wall {
                return true
            }
        }
        return false
    }

    private static func tryPlaceWalls(
        grid: inout [[LandscapeCell]],
        coords: [GridCoord],
        protectedKeys: Set<String>,
        deployZones: [GridCoord],
        seamCol: Int,
        allowSeamWalls: Bool
    ) -> Bool {
        let height = grid.count
        let width = grid[0].count
        var toChange: [(Int, Int)] = []

        for pt in coords {
            if pt.col < 0 || pt.col >= width || pt.row < 0 || pt.row >= height { continue }
            if protectedKeys.contains(Pathfinding.coordKey(pt.col, pt.row)) { return false }
            if pt.col == seamCol {
                if !allowSeamWalls { return false }
                if connectorGateRows.contains(pt.row - 1) { return false }
            }
            if grid[pt.row][pt.col].kind == .wall { continue }
            toChange.append((pt.col, pt.row))
        }

        if toChange.isEmpty { return false }

        for (c, r) in toChange {
            setCellKind(&grid[r][c], .wall)
        }

        let hasBlob = toChange.contains { createsThickBlob(grid, col: $0.0, row: $0.1) }
        if hasBlob {
            for (c, r) in toChange { setCellKind(&grid[r][c], .ground) }
            return false
        }

        if !analyzeLandscapeConnectivity(grid: grid, deployZones: deployZones, seamCol: seamCol) {
            for (c, r) in toChange { setCellKind(&grid[r][c], .ground) }
            return false
        }
        return true
    }

    private static func applyBestEffortWalls(
        grid: inout [[LandscapeCell]],
        coords: [GridCoord],
        protectedKeys: Set<String>,
        deployZones: [GridCoord],
        seamCol: Int,
        allowSeamWalls: Bool
    ) {
        for pt in coords {
            _ = tryPlaceWalls(grid: &grid, coords: [pt], protectedKeys: protectedKeys, deployZones: deployZones, seamCol: seamCol, allowSeamWalls: allowSeamWalls)
        }
    }

    private static func countWalls(_ grid: [[LandscapeCell]]) -> Int {
        grid.reduce(0) { $0 + $1.filter { $0.kind == .wall }.count }
    }

    private static func getTargetWallBudget(_ openness: HalfOpenness, rng: inout SeededRng) -> Int {
        switch openness {
        case .open: return rng.int(8, 11)
        case .balanced: return rng.int(12, 16)
        case .maze: return rng.int(17, 22)
        }
    }

    private static func sculptArchetypeWalls(
        grid: inout [[LandscapeCell]],
        archetype: MapArchetypeId,
        openness: HalfOpenness,
        protectedKeys: Set<String>,
        deployZones: [GridCoord],
        rng: inout SeededRng
    ) {
        let width = grid[0].count
        let seamCol = width - 1
        let allowSeamWalls = openness != .open

        switch archetype {
        case .openCourtyard:
            let topCol = rng.int(2, 4)
            let botCol = rng.int(3, 5)
            _ = tryPlaceWalls(grid: &grid, coords: [GridCoord(col: topCol, row: 2), GridCoord(col: topCol + 1, row: 2)], protectedKeys: protectedKeys, deployZones: deployZones, seamCol: seamCol, allowSeamWalls: allowSeamWalls)
            _ = tryPlaceWalls(grid: &grid, coords: [GridCoord(col: botCol, row: 6), GridCoord(col: botCol + 1, row: 6)], protectedKeys: protectedKeys, deployZones: deployZones, seamCol: seamCol, allowSeamWalls: allowSeamWalls)
            applyBestEffortWalls(grid: &grid, coords: [GridCoord(col: rng.pick([2, 3]), row: 0), GridCoord(col: rng.pick([4, 5]), row: 8)], protectedKeys: protectedKeys, deployZones: deployZones, seamCol: seamCol, allowSeamWalls: allowSeamWalls)

        case .twinBastions:
            let c1 = rng.int(2, 4)
            let c2 = min(width - 2, max(2, c1 + rng.pick([-1, 0, 1])))
            _ = tryPlaceWalls(grid: &grid, coords: [GridCoord(col: c1, row: 2), GridCoord(col: c1 + 1, row: 2), GridCoord(col: c1, row: 3)], protectedKeys: protectedKeys, deployZones: deployZones, seamCol: seamCol, allowSeamWalls: allowSeamWalls)
            _ = tryPlaceWalls(grid: &grid, coords: [GridCoord(col: c2, row: 5), GridCoord(col: c2, row: 6), GridCoord(col: c2 + 1, row: 6)], protectedKeys: protectedKeys, deployZones: deployZones, seamCol: seamCol, allowSeamWalls: allowSeamWalls)

        case .bunkerFlanks:
            let colA = rng.int(2, 3)
            let colB = rng.int(4, 5)
            applyBestEffortWalls(grid: &grid, coords: [GridCoord(col: colA, row: 5), GridCoord(col: colA, row: 6), GridCoord(col: colA + 1, row: 6), GridCoord(col: colA + 2, row: 6)], protectedKeys: protectedKeys, deployZones: deployZones, seamCol: seamCol, allowSeamWalls: allowSeamWalls)
            applyBestEffortWalls(grid: &grid, coords: [GridCoord(col: colA, row: 1), GridCoord(col: colA, row: 2), GridCoord(col: colA, row: 3)], protectedKeys: protectedKeys, deployZones: deployZones, seamCol: seamCol, allowSeamWalls: allowSeamWalls)
            applyBestEffortWalls(grid: &grid, coords: [GridCoord(col: colB, row: 4), GridCoord(col: colB, row: 5), GridCoord(col: colB, row: 6)], protectedKeys: protectedKeys, deployZones: deployZones, seamCol: seamCol, allowSeamWalls: allowSeamWalls)

        case .centerBulwark:
            let centerC = rng.pick([3, 4])
            applyBestEffortWalls(grid: &grid, coords: [GridCoord(col: centerC, row: 3), GridCoord(col: centerC, row: 4), GridCoord(col: centerC, row: 5), GridCoord(col: centerC + 1, row: 4)], protectedKeys: protectedKeys, deployZones: deployZones, seamCol: seamCol, allowSeamWalls: allowSeamWalls)
            let wingC = centerC == 3 ? 5 : 2
            applyBestEffortWalls(grid: &grid, coords: [GridCoord(col: wingC, row: 1), GridCoord(col: wingC, row: 2), GridCoord(col: wingC, row: 6), GridCoord(col: wingC, row: 7)], protectedKeys: protectedKeys, deployZones: deployZones, seamCol: seamCol, allowSeamWalls: allowSeamWalls)

        case .switchbackCorridors:
            let flip = rng.chance(0.5)
            let wall1Rows = flip ? [0, 1, 2, 3] : [5, 6, 7, 8]
            let wall2Rows = flip ? [5, 6, 7, 8] : [0, 1, 2, 3]
            let wall3Rows = flip ? [2, 3, 4] : [4, 5, 6]
            applyBestEffortWalls(grid: &grid, coords: wall1Rows.map { GridCoord(col: 2, row: $0) }, protectedKeys: protectedKeys, deployZones: deployZones, seamCol: seamCol, allowSeamWalls: allowSeamWalls)
            applyBestEffortWalls(grid: &grid, coords: wall2Rows.map { GridCoord(col: 4, row: $0) }, protectedKeys: protectedKeys, deployZones: deployZones, seamCol: seamCol, allowSeamWalls: allowSeamWalls)
            applyBestEffortWalls(grid: &grid, coords: wall3Rows.map { GridCoord(col: 6, row: $0) }, protectedKeys: protectedKeys, deployZones: deployZones, seamCol: seamCol, allowSeamWalls: allowSeamWalls)

        case .canyonChokes:
            let chokeCol = rng.pick([4, 5])
            applyBestEffortWalls(grid: &grid, coords: [0, 2, 3, 5, 6, 8].map { GridCoord(col: chokeCol, row: $0) }, protectedKeys: protectedKeys, deployZones: deployZones, seamCol: seamCol, allowSeamWalls: allowSeamWalls)
            let rearCol = max(2, chokeCol - 2)
            applyBestEffortWalls(grid: &grid, coords: [GridCoord(col: rearCol, row: 2), GridCoord(col: rearCol, row: 3), GridCoord(col: rearCol, row: 5), GridCoord(col: rearCol, row: 6)], protectedKeys: protectedKeys, deployZones: deployZones, seamCol: seamCol, allowSeamWalls: allowSeamWalls)
        }
    }

    private static func sculptAdditionalWallBlocks(
        grid: inout [[LandscapeCell]],
        openness: HalfOpenness,
        protectedKeys: Set<String>,
        deployZones: [GridCoord],
        rng: inout SeededRng
    ) {
        let seamCol = grid[0].count - 1
        let allowSeamWalls = openness != .open
        let target = getTargetWallBudget(openness, rng: &rng)

        let shapes: [[(Int, Int)]] = openness == .maze
            ? [[(0, 0), (0, 1), (0, 2)], [(0, 0), (1, 0), (0, 1)], [(0, 0), (1, 0), (1, 1)], [(0, 0), (0, 1)], [(0, 0), (1, 0)]]
            : [[(0, 0), (1, 0)], [(0, 0), (0, 1)], [(0, 0), (1, 0), (0, 1)], [(0, 0)]]

        var attempts = 0
        while countWalls(grid) < target && attempts < 120 {
            attempts += 1
            let col = rng.int(1, allowSeamWalls ? seamCol : seamCol - 1)
            let row = rng.int(0, mapHeight - 1)
            let shape = rng.pick(shapes)
            let coords = shape.map { GridCoord(col: col + $0.0, row: row + $0.1) }

            if openness != .maze {
                var adjacentExisting = 0
                for pt in coords {
                    for (dc, dr) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
                        if grid[safe: pt.row + dr]?[safe: pt.col + dc]?.kind == .wall {
                            adjacentExisting += 1
                        }
                    }
                }
                if adjacentExisting > 1 { continue }
            }

            _ = tryPlaceWalls(grid: &grid, coords: coords, protectedKeys: protectedKeys, deployZones: deployZones, seamCol: seamCol, allowSeamWalls: allowSeamWalls)
        }

        if openness != .open {
            let seamCount = openness == .maze ? rng.int(2, 3) : rng.int(1, 2)
            let seamRows = Array(rng.shuffle([0, 3, 6]).prefix(seamCount))
            for r in seamRows {
                if countWalls(grid) >= target + 2 { break }
                _ = tryPlaceWalls(grid: &grid, coords: [GridCoord(col: seamCol, row: r)], protectedKeys: protectedKeys, deployZones: deployZones, seamCol: seamCol, allowSeamWalls: true)
            }
        }
    }

    private static func mirrorGridHorizontally(
        localGrid: [[LandscapeCell]],
        localDeployZones: [GridCoord],
        side: ArenaSide
    ) -> (cells: [[LandscapeCell]], deployZones: [GridCoord], seamCol: Int) {
        let height = localGrid.count
        let width = localGrid[0].count
        let mirror = side == .red
        let seamCol = mirror ? 0 : width - 1
        let mapCol: (Int) -> Int = { mirror ? width - 1 - $0 : $0 }

        let deployZones = localDeployZones.map { GridCoord(col: mapCol($0.col), row: $0.row) }
        let deploySet = Set(deployZones.map { Pathfinding.coordKey($0.col, $0.row) })
        let gateSet = Set(connectorGateRows)

        var cells: [[LandscapeCell]] = []
        for row in 0..<height {
            var outRow = Array(repeating: localGrid[row][0], count: width)
            for localCol in 0..<width {
                let src = localGrid[row][localCol]
                let col = mapCol(localCol)
                outRow[col] = LandscapeCell(
                    col: col,
                    row: row,
                    kind: src.kind,
                    elevation: src.elevation,
                    walkable: src.walkable,
                    blocksLos: src.blocksLos,
                    isConnectorGate: col == seamCol && gateSet.contains(row),
                    isDeployZone: deploySet.contains(Pathfinding.coordKey(col, row))
                )
            }
            cells.append(outRow)
        }
        return (cells, deployZones, seamCol)
    }

    private static func analyzeLandscapeConnectivity(grid: [[LandscapeCell]], deployZones: [GridCoord], seamCol: Int) -> Bool {
        guard !deployZones.isEmpty else { return false }
        let reachable = Pathfinding.floodFillReachable(grid, start: deployZones[0])
        for row in connectorGateRows {
            let cell = grid[row][seamCol]
            if !cell.walkable || cell.elevation != 0 || !reachable.contains(Pathfinding.coordKey(seamCol, row)) {
                return false
            }
        }
        for dz in deployZones {
            if !grid[dz.row][dz.col].walkable || !reachable.contains(Pathfinding.coordKey(dz.col, dz.row)) {
                return false
            }
        }
        for r in 0..<grid.count {
            for c in 0..<grid[r].count {
                if grid[r][c].walkable && !reachable.contains(Pathfinding.coordKey(c, r)) {
                    return false
                }
            }
        }
        return true
    }
}

private nonisolated enum PortraitMapRotation {
    /// 90° counter-clockwise: landscape (col, row) → portrait (row, width-1-col).
    static func rotateHalf(_ half: LandscapeHalf) -> MapHalf {
        let newWidth = half.height
        let newHeight = half.width
        var cells = Array(
            repeating: Array(
                repeating: MapCell(col: 0, row: 0, kind: .ground, elevation: 0, walkable: true, blocksLos: false, isConnectorGate: false, isDeployZone: false),
                count: newWidth
            ),
            count: newHeight
        )

        for row in 0..<half.height {
            for col in 0..<half.width {
                let src = half.cells[row][col]
                let newCol = row
                let newRow = half.width - 1 - col
                cells[newRow][newCol] = MapCell(
                    col: newCol,
                    row: newRow,
                    kind: src.kind,
                    elevation: src.elevation,
                    walkable: src.walkable,
                    blocksLos: src.blocksLos,
                    isConnectorGate: src.isConnectorGate,
                    isDeployZone: src.isDeployZone
                )
            }
        }

        let deployZones = half.deployZones.map { dz in
            GridCoord(col: dz.row, row: half.width - 1 - dz.col)
        }
        let seamRow = half.width - 1 - half.seamCol
        let metrics = computeHalfMetrics(cells: cells, deployZones: deployZones, seamRow: seamRow)

        let verification = Pathfinding.analyzeHalfConnectivity(
            grid: cells,
            deployZones: deployZones,
            seamRow: seamRow,
            connectorGateCols: MapConstants.connectorGateCols
        )
        if !verification.connected {
            fatalError("Rotated half-map \"\(half.seed)\" (\(half.side.rawValue)) failed connectivity verification")
        }

        return MapHalf(
            id: half.id,
            seed: half.seed,
            side: half.side,
            openness: half.openness,
            archetype: half.archetype,
            displayName: half.displayName,
            tagline: half.tagline,
            width: newWidth,
            height: newHeight,
            seamRow: seamRow,
            connectorGateCols: MapConstants.connectorGateCols,
            deployZones: deployZones,
            cells: cells,
            metrics: metrics
        )
    }

    private static func computeHalfMetrics(cells: [[MapCell]], deployZones: [GridCoord], seamRow: Int) -> HalfMapMetrics {
        let height = cells.count
        let width = cells[0].count
        let totalTiles = width * height
        var wallTiles = 0
        for r in 0..<height {
            for c in 0..<width where cells[r][c].kind == .wall {
                wallTiles += 1
            }
        }
        let walkableTiles = totalTiles - wallTiles
        let centerDeploy = deployZones.count > 1 ? deployZones[1] : deployZones[0]
        let centerGate = GridCoord(col: MapConstants.connectorGateCols[1], row: seamRow)
        let path = Pathfinding.findShortestPath(cells, start: centerDeploy, goal: centerGate)
        let shortestMidlineSteps = path.map { max(0, $0.count - 1) } ?? height
        return HalfMapMetrics(
            totalTiles: totalTiles,
            walkableTiles: walkableTiles,
            wallTiles: wallTiles,
            walkablePercent: Int((Double(walkableTiles) / Double(totalTiles) * 100).rounded()),
            wallPercent: Int((Double(wallTiles) / Double(totalTiles) * 100).rounded()),
            shortestMidlineSteps: shortestMidlineSteps
        )
    }
}

private nonisolated extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
