import Foundation

nonisolated enum ArenaStitcher {
    static func validateStitchedArena(
        blueHalf: MapHalf,
        redHalf: MapHalf,
        cells: [[StitchedCell]],
        blueDeployZones: [GridCoord],
        redDeployZones: [GridCoord]
    ) -> StitchedValidationResult {
        var errors: [String] = []

        if blueHalf.side != .blue {
            errors.append("Bottom half must have side \"blue\", received \"\(blueHalf.side.rawValue)\".")
        }
        if redHalf.side != .red {
            errors.append("Top half must have side \"red\", received \"\(redHalf.side.rawValue)\".")
        }
        if blueHalf.width != MapConstants.mapWidth || redHalf.width != MapConstants.mapWidth {
            errors.append("Both halves must have equal width \(MapConstants.mapWidth) (got \(blueHalf.width) and \(redHalf.width)).")
        }
        if blueHalf.height != MapConstants.halfHeight || redHalf.height != MapConstants.halfHeight {
            errors.append("Half heights must equal \(MapConstants.halfHeight) (got \(blueHalf.height) and \(redHalf.height)).")
        }

        let seamSplitRow = redHalf.height
        let redSeamRow = seamSplitRow - 1
        let blueSeamRow = seamSplitRow

        if blueHalf.connectorGateCols != redHalf.connectorGateCols {
            errors.append("Connector gate column mismatch across midline seam.")
        }

        var reachableGates: [Int] = []
        for col in MapConstants.connectorGateCols {
            let topCell = cells[safe: redSeamRow]?[safe: col]
            let bottomCell = cells[safe: blueSeamRow]?[safe: col]
            if topCell == nil || bottomCell == nil {
                errors.append("Connector gate column \(col) missing seam cell.")
                continue
            }
            if !bottomCell!.walkable || bottomCell!.elevation != 0 {
                errors.append("Blue seam gate at column \(col) is not elevation-0 walkable ground.")
            }
            if !topCell!.walkable || topCell!.elevation != 0 {
                errors.append("Red seam gate at column \(col) is not elevation-0 walkable ground.")
            }
            if !Pathfinding.canStepBetween(bottomCell!, topCell!) {
                errors.append("Cannot step across midline gate at column \(col).")
            }
        }

        var blueDeployReachableCount = 0
        var redDeployReachableCount = 0
        guard let start = blueDeployZones.first else {
            errors.append("Blue half has no deployment zones.")
            return StitchedValidationResult(valid: false, errors: errors, reachableGates: reachableGates, blueDeployReachableCount: 0, redDeployReachableCount: 0)
        }

        let reachable = Pathfinding.floodFillReachable(cells, start: start)
        for dz in blueDeployZones {
            if reachable.contains(Pathfinding.coordKey(dz.col, dz.row)) {
                blueDeployReachableCount += 1
            } else {
                errors.append("Blue deploy zone (\(dz.col),\(dz.row)) is unreachable.")
            }
        }
        for dz in redDeployZones {
            if reachable.contains(Pathfinding.coordKey(dz.col, dz.row)) {
                redDeployReachableCount += 1
            } else {
                errors.append("Red deploy zone (\(dz.col),\(dz.row)) is unreachable from Blue side.")
            }
        }
        for col in MapConstants.connectorGateCols {
            if reachable.contains(Pathfinding.coordKey(col, blueSeamRow)) && reachable.contains(Pathfinding.coordKey(col, redSeamRow)) {
                reachableGates.append(col)
            } else {
                errors.append("Connector gate column \(col) is not transitively connected across the seam.")
            }
        }
        for r in 0..<cells.count {
            for c in 0..<cells[r].count {
                if cells[r][c].walkable && !reachable.contains(Pathfinding.coordKey(c, r)) {
                    errors.append("Walkable tile (\(c),\(r)) is unreachable in stitched arena.")
                }
            }
        }

        return StitchedValidationResult(
            valid: errors.isEmpty,
            errors: errors,
            reachableGates: reachableGates,
            blueDeployReachableCount: blueDeployReachableCount,
            redDeployReachableCount: redDeployReachableCount
        )
    }

    static func stitch(blueHalf: MapHalf, redHalf: MapHalf) -> StitchedArena {
        let seamSplitRow = redHalf.height
        let totalHeight = blueHalf.height + redHalf.height
        let width = min(blueHalf.width, redHalf.width)

        var cells: [[StitchedCell]] = []
        for localRow in 0..<redHalf.height {
            var rowCells: [StitchedCell] = []
            for col in 0..<width {
                rowCells.append(StitchedCell(from: redHalf.cells[localRow][col], row: localRow, localRow: localRow, side: .red))
            }
            cells.append(rowCells)
        }
        for localRow in 0..<blueHalf.height {
            let worldRow = seamSplitRow + localRow
            var rowCells: [StitchedCell] = []
            for col in 0..<width {
                var src = blueHalf.cells[localRow][col]
                src.row = worldRow
                rowCells.append(StitchedCell(from: src, row: worldRow, localRow: localRow, side: .blue))
            }
            cells.append(rowCells)
        }

        let redDeployZones = redHalf.deployZones
        let blueDeployZones = blueHalf.deployZones.map { GridCoord(col: $0.col, row: seamSplitRow + $0.row) }

        let validation = validateStitchedArena(
            blueHalf: blueHalf,
            redHalf: redHalf,
            cells: cells,
            blueDeployZones: blueDeployZones,
            redDeployZones: redDeployZones
        )
        let verifiedRoutes = validation.valid
            ? computeVerifiedLaneRoutes(cells: cells, seamSplitRow: seamSplitRow, blueDeployZones: blueDeployZones, redDeployZones: redDeployZones)
            : []

        return StitchedArena(
            id: "\(blueHalf.id)__\(redHalf.id)",
            blueHalf: blueHalf,
            redHalf: redHalf,
            width: width,
            height: totalHeight,
            seamSplitRow: seamSplitRow,
            connectorGateCols: MapConstants.connectorGateCols,
            blueDeployZones: blueDeployZones,
            redDeployZones: redDeployZones,
            cells: cells,
            verifiedRoutes: verifiedRoutes,
            validation: validation
        )
    }

    private static func computeVerifiedLaneRoutes(
        cells: [[StitchedCell]],
        seamSplitRow: Int,
        blueDeployZones: [GridCoord],
        redDeployZones: [GridCoord]
    ) -> [VerifiedLaneRoute] {
        var routes: [VerifiedLaneRoute] = []
        let redSeamRow = seamSplitRow - 1
        let blueSeamRow = seamSplitRow
        for i in 0..<MapConstants.connectorGateCols.count {
            let gateCol = MapConstants.connectorGateCols[i]
            let fromDeploy = i < blueDeployZones.count ? blueDeployZones[i] : blueDeployZones[0]
            let toDeploy = i < redDeployZones.count ? redDeployZones[i] : redDeployZones[0]
            let blueGate = GridCoord(col: gateCol, row: blueSeamRow)
            let redGate = GridCoord(col: gateCol, row: redSeamRow)
            if let legBlue = Pathfinding.findShortestPath(cells, start: fromDeploy, goal: blueGate),
               let legRed = Pathfinding.findShortestPath(cells, start: redGate, goal: toDeploy) {
                routes.append(VerifiedLaneRoute(gateCol: gateCol, fromDeploy: fromDeploy, toDeploy: toDeploy, path: legBlue + legRed))
            }
        }
        return routes
    }
}

private nonisolated extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
