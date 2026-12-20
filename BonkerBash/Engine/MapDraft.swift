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
}
