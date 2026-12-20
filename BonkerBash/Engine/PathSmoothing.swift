import Foundation

nonisolated enum PathSmoothing {
    static let maxPathTiles = 6.0
    static let maxPathTurnAngleDeg = 95.0
    static let maxPathHeadingSpreadDeg = 105.0

    private static let minStepCos = cos(maxPathTurnAngleDeg * .pi / 180)
    private static let minHeadingCos = cos(maxPathHeadingSpreadDeg * .pi / 180)

    static func tileCenter(_ coord: GridCoord) -> ArenaPoint {
        ArenaPoint(col: Double(coord.col) + 0.5, row: Double(coord.row) + 0.5)
    }

    static func pointToTile(_ pt: ArenaPoint, width: Int, height: Int) -> GridCoord {
        GridCoord(
            col: max(0, min(width - 1, Int(floor(pt.col)))),
            row: max(0, min(height - 1, Int(floor(pt.row))))
        )
    }

    static func dist(_ a: ArenaPoint, _ b: ArenaPoint) -> Double {
        hypot(a.col - b.col, a.row - b.row)
    }

    static func computePolylineLength(_ points: [ArenaPoint]) -> Double {
        guard points.count > 1 else { return 0 }
        var total = 0.0
        for i in 1..<points.count {
            total += dist(points[i - 1], points[i])
        }
        return total
    }

    static func isArenaPointWalkable(_ arena: StitchedArena, _ pt: ArenaPoint) -> Bool {
        let c = Int(floor(pt.col))
        let r = Int(floor(pt.row))
        if c < 0 || c >= arena.width || r < 0 || r >= arena.height { return false }
        return arena.cells[r][c].walkable
    }

    static func isSegmentClearOfWalls(_ arena: StitchedArena, _ a: ArenaPoint, _ b: ArenaPoint) -> Bool {
        let length = dist(a, b)
        if length < 0.001 { return isArenaPointWalkable(arena, a) }
        let steps = max(4, Int(ceil(length * 8)))
        for i in 0...steps {
            let t = Double(i) / Double(steps)
            let col = a.col + (b.col - a.col) * t
            let row = a.row + (b.row - a.row) * t
            if !isArenaPointWalkable(arena, ArenaPoint(col: col, row: row)) { return false }
            let dx = b.col - a.col
            let dy = b.row - a.row
            let nx = (-dy / length) * 0.14
            let ny = (dx / length) * 0.14
            if i > 0 && i < steps {
                if !isArenaPointWalkable(arena, ArenaPoint(col: col + nx, row: row + ny))
                    || !isArenaPointWalkable(arena, ArenaPoint(col: col - nx, row: row - ny)) {
                    return false
                }
            }
        }
        return true
    }

    static func snapPointToWalkable(_ arena: StitchedArena, raw: ArenaPoint, hintFrom: ArenaPoint? = nil) -> (point: ArenaPoint, snapped: Bool) {
        let clamped = clampToArena(arena, raw)
        if isArenaPointWalkable(arena, clamped) {
            return (clamped, false)
        }
        let baseTile = pointToTile(clamped, width: arena.width, height: arena.height)
        let maxRadius = max(arena.width, arena.height)
        var bestPoint: ArenaPoint?
        var bestScore = Double.infinity

        for radius in 1...maxRadius {
            for dr in -radius...radius {
                for dc in -radius...radius {
                    if max(abs(dc), abs(dr)) != radius { continue }
                    let c = baseTile.col + dc
                    let r = baseTile.row + dr
                    if c < 0 || c >= arena.width || r < 0 || r >= arena.height { continue }
                    if !arena.cells[r][c].walkable { continue }
                    let center = tileCenter(GridCoord(col: c, row: r))
                    var score = dist(clamped, center)
                    if let hintFrom {
                        score += dist(hintFrom, center) * 0.04
                    }
                    if score < bestScore {
                        bestScore = score
                        bestPoint = center
                    }
                }
            }
            if let bestPoint {
                return (bestPoint, true)
            }
        }
        return (clamped, true)
    }

    static func constrainRawStroke(arena: StitchedArena, origin: GridCoord, rawPoints: [ArenaPoint], maxTiles: Double = maxPathTiles) -> (points: [ArenaPoint], lengthTiles: Double, wasClampedToMaxLength: Bool, wasAngleLimited: Bool) {
        let start = tileCenter(origin)
        var out: [ArenaPoint] = [start]
        var accumLen = 0.0
        var wasClampedToMaxLength = false
        var wasAngleLimited = false
        var initialDir: (ux: Double, uy: Double)?
        var prevDir: (ux: Double, uy: Double)?

        for raw in rawPoints {
            let pt = clampToArena(arena, raw)
            let last = out[out.count - 1]
            let segDx = pt.col - last.col
            let segDy = pt.row - last.row
            let segLen = hypot(segDx, segDy)
            if segLen < 0.22 { continue }
            let ux = segDx / segLen
            let uy = segDy / segLen

            if let prevDir, let initialDir, accumLen >= 0.75 {
                let stepDot = prevDir.ux * ux + prevDir.uy * uy
                let headingDot = initialDir.ux * ux + initialDir.uy * uy
                if stepDot < minStepCos || headingDot < minHeadingCos {
                    wasAngleLimited = true
                    continue
                }
            }

            if accumLen + segLen >= maxTiles {
                let remaining = max(0, maxTiles - accumLen)
                if remaining > 0.05 {
                    out.append(ArenaPoint(col: last.col + ux * remaining, row: last.row + uy * remaining))
                    accumLen = maxTiles
                }
                wasClampedToMaxLength = true
                break
            }

            out.append(pt)
            accumLen += segLen
            prevDir = (ux, uy)
            if initialDir == nil && accumLen >= 0.65 {
                let overallDx = pt.col - start.col
                let overallDy = pt.row - start.row
                let overallLen = hypot(overallDx, overallDy)
                if overallLen > 0.01 {
                    initialDir = (overallDx / overallLen, overallDy / overallLen)
                }
            }
        }

        return (out, accumLen, wasClampedToMaxLength, wasAngleLimited)
    }

    static func buildDefaultSquadPath(arena: StitchedArena, origin: GridCoord, side: ArenaSide, orderCategory: OrderCategory) -> SmoothedPathResult {
        let start = tileCenter(origin)
        let nearestGateCol = MapConstants.connectorGateCols.reduce(MapConstants.connectorGateCols[0]) { best, candidate in
            abs(candidate - origin.col) < abs(best - origin.col) ? candidate : best
        }
        let defaultBudget = orderCategory == .ranged ? min(4.5, maxPathTiles) : maxPathTiles
        let seamBlueRow = arena.seamSplitRow
        let seamRedRow = arena.seamSplitRow - 1
        let targetRow: Int
        if side == .blue {
            targetRow = orderCategory == .ranged
                ? max(seamBlueRow + 1, origin.row - 4)
                : max(1, origin.row - 5)
        } else {
            targetRow = orderCategory == .ranged
                ? min(seamRedRow - 1, origin.row + 4)
                : min(arena.height - 2, origin.row + 5)
        }

        let gateAnchor = GridCoord(col: nearestGateCol, row: side == .blue ? seamBlueRow : seamRedRow)
        let endGoal = GridCoord(col: nearestGateCol, row: targetRow)
        let snappedEnd = snapPointToWalkable(arena, raw: tileCenter(endGoal), hintFrom: tileCenter(gateAnchor)).point

        let rawWaypoints: [ArenaPoint] = orderCategory == .ranged
            ? [start, snappedEnd]
            : [start, tileCenter(gateAnchor), snappedEnd]

        var baseWaypoints: [ArenaPoint] = [rawWaypoints[0]]
        for i in 1..<rawWaypoints.count {
            if dist(baseWaypoints[baseWaypoints.count - 1], rawWaypoints[i]) >= 0.65 {
                baseWaypoints.append(rawWaypoints[i])
            }
        }
        if baseWaypoints.count < 2 {
            baseWaypoints.append(tileCenter(gateAnchor))
        }

        let rawRouted = buildWalkableRoutedPath(arena: arena, waypoints: baseWaypoints)
        let truncated = truncateWalkablePolyline(arena: arena, routedPath: rawRouted, maxTiles: defaultBudget)
        let waypoints = syncWaypointsToRoutedPath(arena: arena, waypoints: baseWaypoints, routedPath: truncated.points, wasTruncated: truncated.truncated)

        return SmoothedPathResult(
            waypoints: waypoints,
            routedPath: truncated.points,
            pathLengthTiles: (truncated.lengthTiles * 10).rounded() / 10,
            wasClampedToMaxLength: false,
            wasAngleLimited: false,
            snappedWaypointCount: 0,
            usedDefaultPath: true
        )
    }

    static func smoothAndSnapPath(arena: StitchedArena, origin: GridCoord, rawPoints: [ArenaPoint], side: ArenaSide, orderCategory: OrderCategory) -> SmoothedPathResult {
        let start = tileCenter(origin)
        let constrained = constrainRawStroke(arena: arena, origin: origin, rawPoints: rawPoints)
        if constrained.points.count < 2 || constrained.lengthTiles < 0.75 {
            return buildDefaultSquadPath(arena: arena, origin: origin, side: side, orderCategory: orderCategory)
        }

        let simplified = capToWaypointRange(constrained.points)
        var snappedWaypoints: [ArenaPoint] = [start]
        var snappedCount = 0
        for i in 1..<simplified.count {
            let prev = snappedWaypoints[snappedWaypoints.count - 1]
            let snap = snapPointToWalkable(arena, raw: simplified[i], hintFrom: prev)
            if snap.snapped { snappedCount += 1 }
            if dist(prev, snap.point) >= 0.45 {
                snappedWaypoints.append(snap.point)
            }
        }

        if snappedWaypoints.count < 2 {
            var fallback = buildDefaultSquadPath(arena: arena, origin: origin, side: side, orderCategory: orderCategory)
            fallback.snappedWaypointCount = snappedCount
            fallback.wasAngleLimited = constrained.wasAngleLimited
            return fallback
        }

        let baseWaypoints = Array(snappedWaypoints.prefix(4))
        let rawRouted = buildWalkableRoutedPath(arena: arena, waypoints: baseWaypoints)
        let truncated = truncateWalkablePolyline(arena: arena, routedPath: rawRouted, maxTiles: maxPathTiles)
        let finalWaypoints = syncWaypointsToRoutedPath(arena: arena, waypoints: baseWaypoints, routedPath: truncated.points, wasTruncated: truncated.truncated)

        return SmoothedPathResult(
            waypoints: finalWaypoints,
            routedPath: truncated.points,
            pathLengthTiles: (truncated.lengthTiles * 10).rounded() / 10,
            wasClampedToMaxLength: constrained.wasClampedToMaxLength || truncated.truncated,
            wasAngleLimited: constrained.wasAngleLimited,
            snappedWaypointCount: snappedCount,
            usedDefaultPath: false
        )
    }

    private static func clampToArena(_ arena: StitchedArena, _ pt: ArenaPoint) -> ArenaPoint {
        ArenaPoint(
            col: max(0.18, min(Double(arena.width) - 0.18, pt.col)),
            row: max(0.18, min(Double(arena.height) - 0.18, pt.row))
        )
    }

    private static func perpendicularDistance(_ pt: ArenaPoint, lineStart: ArenaPoint, lineEnd: ArenaPoint) -> Double {
        let dx = lineEnd.col - lineStart.col
        let dy = lineEnd.row - lineStart.row
        let mag = hypot(dx, dy)
        if mag < 0.0001 { return dist(pt, lineStart) }
        return abs(dy * pt.col - dx * pt.row + lineEnd.col * lineStart.row - lineEnd.row * lineStart.col) / mag
    }

    private static func rdpSimplify(_ points: [ArenaPoint], epsilon: Double) -> [ArenaPoint] {
        if points.count <= 2 { return points }
        var maxDist = -1.0
        var maxIndex = 0
        let first = points[0]
        let last = points[points.count - 1]
        for i in 1..<(points.count - 1) {
            let d = perpendicularDistance(points[i], lineStart: first, lineEnd: last)
            if d > maxDist {
                maxDist = d
                maxIndex = i
            }
        }
        if maxDist > epsilon {
            let left = rdpSimplify(Array(points[0...maxIndex]), epsilon: epsilon)
            let right = rdpSimplify(Array(points[maxIndex...]), epsilon: epsilon)
            return Array(left.dropLast()) + right
        }
        return [first, last]
    }

    private static func capToWaypointRange(_ points: [ArenaPoint]) -> [ArenaPoint] {
        if points.count <= 2 { return points }
        var candidate = points
        var epsilon = 0.42
        while candidate.count > 4 && epsilon < 6 {
            candidate = rdpSimplify(points, epsilon: epsilon)
            epsilon += 0.24
        }
        if candidate.count == 2 && points.count > 2 {
            var peakDist = 0.0
            var peakIdx = -1
            for i in 1..<(points.count - 1) {
                let d = perpendicularDistance(points[i], lineStart: points[0], lineEnd: points[points.count - 1])
                if d > peakDist {
                    peakDist = d
                    peakIdx = i
                }
            }
            if peakIdx > 0 && peakDist >= 0.44 {
                return [points[0], points[peakIdx], points[points.count - 1]]
            }
        }
        if candidate.count > 4 {
            let first = candidate[0]
            let last = candidate[candidate.count - 1]
            let mid1 = candidate[candidate.count / 3]
            let mid2 = candidate[(candidate.count * 2) / 3]
            return [first, mid1, mid2, last]
        }
        return candidate
    }

    private static func buildWalkableRoutedPath(arena: StitchedArena, waypoints: [ArenaPoint]) -> [ArenaPoint] {
        if waypoints.count <= 1 { return waypoints }
        var routed: [ArenaPoint] = [waypoints[0]]
        for i in 0..<(waypoints.count - 1) {
            let a = waypoints[i]
            let b = waypoints[i + 1]
            if isSegmentClearOfWalls(arena, a, b) {
                routed.append(b)
                continue
            }
            let startTile = pointToTile(a, width: arena.width, height: arena.height)
            let endTile = pointToTile(b, width: arena.width, height: arena.height)
            guard let tilePath = Pathfinding.findShortestPath(arena.cells, start: startTile, goal: endTile), tilePath.count > 1 else {
                routed.append(b)
                continue
            }
            let rawSegmentPts: [ArenaPoint] = tilePath.enumerated().map { idx, t in
                if idx == 0 { return a }
                if idx == tilePath.count - 1 { return b }
                return tileCenter(t)
            }
            var anchorIdx = 0
            while anchorIdx < rawSegmentPts.count - 1 {
                var furthest = anchorIdx + 1
                if rawSegmentPts.count - 1 > anchorIdx + 1 {
                    for probe in stride(from: rawSegmentPts.count - 1, through: anchorIdx + 2, by: -1) {
                        if isSegmentClearOfWalls(arena, rawSegmentPts[anchorIdx], rawSegmentPts[probe]) {
                            furthest = probe
                            break
                        }
                    }
                }
                let nextPt = rawSegmentPts[furthest]
                if dist(routed[routed.count - 1], nextPt) > 0.08 {
                    routed.append(nextPt)
                }
                anchorIdx = furthest
            }
        }
        return routed
    }

    private static func truncateWalkablePolyline(arena: StitchedArena, routedPath: [ArenaPoint], maxTiles: Double) -> (points: [ArenaPoint], lengthTiles: Double, truncated: Bool) {
        if routedPath.count <= 1 {
            return (routedPath, 0, false)
        }
        var out: [ArenaPoint] = [routedPath[0]]
        var accum = 0.0
        for i in 1..<routedPath.count {
            let prev = routedPath[i - 1]
            let next = routedPath[i]
            let segLen = dist(prev, next)
            if segLen < 0.001 { continue }
            if accum + segLen > maxTiles + 0.001 {
                let remaining = max(0, maxTiles - accum)
                var t = remaining / segLen
                var candidate = ArenaPoint(col: prev.col + (next.col - prev.col) * t, row: prev.row + (next.row - prev.row) * t)
                while t > 0.05 && !isArenaPointWalkable(arena, candidate) {
                    t = max(0, t - 0.08)
                    candidate = ArenaPoint(col: prev.col + (next.col - prev.col) * t, row: prev.row + (next.row - prev.row) * t)
                }
                if isArenaPointWalkable(arena, candidate) && dist(out[out.count - 1], candidate) > 0.08 {
                    out.append(candidate)
                    accum += dist(prev, candidate)
                }
                return (out, accum, true)
            }
            out.append(next)
            accum += segLen
        }
        return (out, accum, false)
    }

    private static func syncWaypointsToRoutedPath(arena: StitchedArena, waypoints: [ArenaPoint], routedPath: [ArenaPoint], wasTruncated: Bool) -> [ArenaPoint] {
        if !wasTruncated || routedPath.count < 2 { return waypoints }
        let cappedEnd = routedPath[routedPath.count - 1]
        let simplified = capToWaypointRange(routedPath)
        var synced: [ArenaPoint] = [routedPath[0]]
        for i in 1..<simplified.count {
            let snapped = snapPointToWalkable(arena, raw: simplified[i], hintFrom: synced[synced.count - 1]).point
            if dist(synced[synced.count - 1], snapped) >= 0.35 {
                synced.append(snapped)
            }
        }
        if synced.count < 2 { return [routedPath[0], cappedEnd] }
        synced[synced.count - 1] = cappedEnd
        return Array(synced.prefix(4))
    }
}

nonisolated struct SmoothedPathResult: Equatable, Sendable {
    var waypoints: [ArenaPoint]
    var routedPath: [ArenaPoint]
    var pathLengthTiles: Double
    var wasClampedToMaxLength: Bool
    var wasAngleLimited: Bool
    var snappedWaypointCount: Int
    var usedDefaultPath: Bool
}
