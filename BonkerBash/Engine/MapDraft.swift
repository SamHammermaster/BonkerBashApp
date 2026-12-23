import Foundation

nonisolated struct DraftCompatibilityMatrixReport: Equatable, Sendable {
    var allPairsValid: Bool
    var pairCount: Int
    var validCount: Int
    var failures: [String]
}

nonisolated enum MapDraft {
    static func create(matchSeed: String) -> MapDraftState {
        var rng = SeededRng(seed: "draft:\(matchSeed)")
        var blueRng = rng.fork("blue")
        var redRng = rng.fork("red")
        let blueOptions = generateThreeSideOptions(matchSeed: matchSeed, side: .blue, rng: &blueRng)
        let redOptions = generateThreeSideOptions(matchSeed: matchSeed, side: .red, rng: &redRng)
        let opponentPickedRedIndex = MapDraftAi.chooseOpponentRedIndex(matchSeed: matchSeed, redOptions: redOptions)
        return MapDraftState(
            matchSeed: matchSeed,
            phase: .selecting,
            blueOptions: blueOptions,
            redOptions: redOptions,
            selectedBlueIndex: nil,
            opponentPickedRedIndex: opponentPickedRedIndex,
            stitchedArena: nil
        )
    }

    static func publicView(_ state: MapDraftState) -> MapDraftPublicView {
        if state.phase == .selecting || state.selectedBlueIndex == nil || state.stitchedArena == nil {
            return .selecting(matchSeed: state.matchSeed, blueOptions: state.blueOptions, opponentOptionCount: 3, opponentHidden: true)
        }
        return .revealed(
            matchSeed: state.matchSeed,
            selectedBlueIndex: state.selectedBlueIndex!,
            stitchedArena: state.stitchedArena!,
            opponentHidden: false
        )
    }

    /// Preview stitch: player's half plus a fogged placeholder opponent half.
    static func previewArena(blueHalf: MapHalf) -> StitchedArena {
        ArenaStitcher.stitch(blueHalf: blueHalf, redHalf: fogRedHalf(matching: blueHalf))
    }

    static func lockInBlueHalf(_ state: MapDraftState, blueIndex: Int) -> MapDraftState {
        let chosenBlue = state.blueOptions[blueIndex]
        let chosenRed = state.redOptions[state.opponentPickedRedIndex]
        var next = state
        next.phase = .revealed
        next.selectedBlueIndex = blueIndex
        next.stitchedArena = ArenaStitcher.stitch(blueHalf: chosenBlue, redHalf: chosenRed)
        return next
    }

    static func verifyAllDraftPairings(_ state: MapDraftState) -> DraftCompatibilityMatrixReport {
        var failures: [String] = []
        var validCount = 0
        for b in 0..<3 {
            for r in 0..<3 {
                let stitched = ArenaStitcher.stitch(blueHalf: state.blueOptions[b], redHalf: state.redOptions[r])
                if stitched.validation.valid {
                    validCount += 1
                } else {
                    failures.append("B\(b)xR\(r): \(stitched.validation.errors.joined(separator: "; "))")
                }
            }
        }
        return DraftCompatibilityMatrixReport(allPairsValid: failures.isEmpty, pairCount: 9, validCount: validCount, failures: failures)
    }

    private static func generateThreeSideOptions(matchSeed: String, side: ArenaSide, rng: inout SeededRng) -> [MapHalf] {
        let opennessProfiles = rng.shuffle(MapConstants.allOpennessProfiles)
        var usedArchetypes = Set<MapArchetypeId>()
        var halves: [MapHalf] = []
        for index in 0..<3 {
            let openness = opennessProfiles[index]
            let pool = MapConstants.archetypesByOpenness[openness]!.filter { !usedArchetypes.contains($0) }
            let archetype = rng.pick(pool.isEmpty ? MapConstants.archetypesByOpenness[openness]! : pool)
            usedArchetypes.insert(archetype)
            halves.append(
                HalfMapGenerator.generate(
                    GenerateHalfMapOptions(
                        seed: "\(matchSeed):\(side.rawValue):opt\(index + 1)",
                        side: side,
                        openness: openness,
                        archetype: archetype,
                        id: "\(matchSeed)-\(side.rawValue)-\(index)"
                    )
                )
            )
        }
        return halves
    }

    private static func fogRedHalf(matching blue: MapHalf) -> MapHalf {
        let width = blue.width
        let height = MapConstants.halfHeight
        var cells: [[MapCell]] = []
        for row in 0..<height {
            var rowCells: [MapCell] = []
            for col in 0..<width {
                let gate = row == height - 1 && MapConstants.connectorGateCols.contains(col)
                rowCells.append(
                    MapCell(
                        col: col,
                        row: row,
                        kind: .ground,
                        elevation: 0,
                        walkable: true,
                        blocksLos: false,
                        isConnectorGate: gate,
                        isDeployZone: false
                    )
                )
            }
            cells.append(rowCells)
        }
        let deployZones = [
            GridCoord(col: 1, row: 1),
            GridCoord(col: 4, row: 1),
            GridCoord(col: 7, row: 1),
        ]
        for zone in deployZones {
            cells[zone.row][zone.col].isDeployZone = true
        }
        return MapHalf(
            id: "fog-red-\(blue.id)",
            seed: blue.seed,
            side: .red,
            openness: .open,
            archetype: .openCourtyard,
            displayName: "Hidden Rival",
            tagline: "Opponent side stays hidden until lock-in.",
            width: width,
            height: height,
            seamRow: height - 1,
            connectorGateCols: MapConstants.connectorGateCols,
            deployZones: deployZones,
            cells: cells,
            metrics: HalfMapMetrics(
                totalTiles: width * height,
                walkableTiles: width * height,
                wallTiles: 0,
                walkablePercent: 100,
                wallPercent: 0,
                shortestMidlineSteps: 1
            )
        )
    }
}
