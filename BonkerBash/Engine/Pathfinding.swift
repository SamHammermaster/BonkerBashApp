import Foundation

nonisolated protocol WalkableCellLike {
    var col: Int { get }
    var row: Int { get }
    var elevation: Int { get }
    var walkable: Bool { get }
}

nonisolated extension MapCell: WalkableCellLike {}
nonisolated extension StitchedCell: WalkableCellLike {}

nonisolated enum Pathfinding {
    private static let orthogonalDirs: [(Int, Int)] = [(1, 0), (-1, 0), (0, 1), (0, -1)]

    static func coordKey(_ col: Int, _ row: Int) -> String { "\(col),\(row)" }

    static func canStepBetween(_ from: WalkableCellLike, _ to: WalkableCellLike) -> Bool {
        guard from.walkable, to.walkable else { return false }
        return abs(from.elevation - to.elevation) <= 1
    }

    static func getStepNeighbors<T: WalkableCellLike>(_ grid: [[T]], col: Int, row: Int) -> [T] {
        let height = grid.count
        guard height > 0 else { return [] }
        let width = grid[0].count
        guard row >= 0, row < height, col >= 0, col < width else { return [] }
        let origin = grid[row][col]
        guard origin.walkable else { return [] }

        var result: [T] = []
        for (dc, dr) in orthogonalDirs {
            let nc = col + dc
            let nr = row + dr
            if nc < 0 || nc >= width || nr < 0 || nr >= height { continue }
            let next = grid[nr][nc]
            if canStepBetween(origin, next) {
                result.append(next)
            }
        }
        return result
    }

    static func floodFillReachable<T: WalkableCellLike>(_ grid: [[T]], start: GridCoord) -> Set<String> {
        var visited = Set<String>()
        guard start.row >= 0, start.row < grid.count, start.col >= 0, start.col < grid[0].count else {
            return visited
        }
        let origin = grid[start.row][start.col]
        guard origin.walkable else { return visited }

        var queue: [GridCoord] = [start]
        visited.insert(coordKey(start.col, start.row))
        var head = 0
        while head < queue.count {
            let curr = queue[head]
            head += 1
            for neighbor in getStepNeighbors(grid, col: curr.col, row: curr.row) {
                let key = coordKey(neighbor.col, neighbor.row)
                if !visited.contains(key) {
                    visited.insert(key)
                    queue.append(GridCoord(col: neighbor.col, row: neighbor.row))
                }
            }
        }
        return visited
    }

    static func findShortestPath<T: WalkableCellLike>(_ grid: [[T]], start: GridCoord, goal: GridCoord) -> [GridCoord]? {
        guard start.row >= 0, start.row < grid.count, start.col >= 0, start.col < grid[0].count,
              goal.row >= 0, goal.row < grid.count, goal.col >= 0, goal.col < grid[0].count
        else { return nil }

        let startCell = grid[start.row][start.col]
        let goalCell = grid[goal.row][goal.col]
        guard startCell.walkable, goalCell.walkable else { return nil }

        let startKey = coordKey(start.col, start.row)
        let goalKey = coordKey(goal.col, goal.row)
        if startKey == goalKey { return [start] }

        var open: [GridCoord] = [start]
        var inOpen: Set<String> = [startKey]
        var closed = Set<String>()
        var cameFrom: [String: GridCoord] = [:]
        var gScore: [String: Double] = [startKey: 0]
        var fScore: [String: Double] = [
            startKey: Double(abs(goal.col - start.col) + abs(goal.row - start.row)),
        ]

        while !open.isEmpty {
            var bestIdx = 0
            var bestF = fScore[coordKey(open[0].col, open[0].row)] ?? .infinity
            for i in 1..<open.count {
                let f = fScore[coordKey(open[i].col, open[i].row)] ?? .infinity
                if f < bestF {
                    bestF = f
                    bestIdx = i
                }
            }

            let current = open.remove(at: bestIdx)
            let currentKey = coordKey(current.col, current.row)
            inOpen.remove(currentKey)

            if currentKey == goalKey {
                var path: [GridCoord] = []
                var trace: GridCoord? = current
                while let node = trace {
                    path.append(node)
                    trace = cameFrom[coordKey(node.col, node.row)]
                }
                return path.reversed()
            }

            closed.insert(currentKey)
            let currentCell = grid[current.row][current.col]
            let currentG = gScore[currentKey] ?? .infinity

            for neighbor in getStepNeighbors(grid, col: current.col, row: current.row) {
                let nKey = coordKey(neighbor.col, neighbor.row)
                if closed.contains(nKey) { continue }

                let stepPenalty = Double(abs(neighbor.elevation - currentCell.elevation)) * 0.08
                let tentativeG = currentG + 1 + stepPenalty
                if tentativeG < (gScore[nKey] ?? .infinity) {
                    cameFrom[nKey] = current
                    gScore[nKey] = tentativeG
                    let h = Double(abs(goal.col - neighbor.col) + abs(goal.row - neighbor.row))
                    fScore[nKey] = tentativeG + h
                    if !inOpen.contains(nKey) {
                        open.append(GridCoord(col: neighbor.col, row: neighbor.row))
                        inOpen.insert(nKey)
                    }
                }
            }
        }

        return nil
    }
}

nonisolated struct HalfConnectivityReport {
    var connected: Bool
    var reachable: Set<String>
    var unreachableGates: [Int]
    var unreachableDeploys: [GridCoord]
    var isolatedWalkables: [GridCoord]
}

nonisolated extension Pathfinding {
    static func analyzeHalfConnectivity(
        grid: [[MapCell]],
        deployZones: [GridCoord],
        seamRow: Int,
        connectorGateCols: [Int]
    ) -> HalfConnectivityReport {
        if deployZones.isEmpty {
            return HalfConnectivityReport(
                connected: false,
                reachable: [],
                unreachableGates: connectorGateCols,
                unreachableDeploys: [],
                isolatedWalkables: []
            )
        }

        let reachable = floodFillReachable(grid, start: deployZones[0])

        var unreachableGates: [Int] = []
        for col in connectorGateCols {
            let cell = (seamRow >= 0 && seamRow < grid.count && col >= 0 && col < grid[seamRow].count)
                ? grid[seamRow][col] : nil
            if cell == nil || cell!.walkable == false || cell!.elevation != 0 || !reachable.contains(coordKey(col, seamRow)) {
                unreachableGates.append(col)
            }
        }

        var unreachableDeploys: [GridCoord] = []
        for dz in deployZones {
            let cell = (dz.row >= 0 && dz.row < grid.count && dz.col >= 0 && dz.col < grid[dz.row].count)
                ? grid[dz.row][dz.col] : nil
            if cell == nil || cell!.walkable == false || !reachable.contains(coordKey(dz.col, dz.row)) {
                unreachableDeploys.append(dz)
            }
        }

        var isolatedWalkables: [GridCoord] = []
        for r in 0..<grid.count {
            for c in 0..<grid[r].count {
                let cell = grid[r][c]
                if cell.walkable && !reachable.contains(coordKey(c, r)) {
                    isolatedWalkables.append(GridCoord(col: c, row: r))
                }
            }
        }

        return HalfConnectivityReport(
            connected: unreachableGates.isEmpty && unreachableDeploys.isEmpty && isolatedWalkables.isEmpty,
            reachable: reachable,
            unreachableGates: unreachableGates,
            unreachableDeploys: unreachableDeploys,
            isolatedWalkables: isolatedWalkables
        )
    }
}
