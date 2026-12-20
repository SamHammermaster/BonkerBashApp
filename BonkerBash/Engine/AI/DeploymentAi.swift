import Foundation

nonisolated enum DeploymentAi {
    private static let preferredCounterClasses: [BonkerClassId: [BonkerClassId]] = [
        .mobber: [.whomper, .brawler, .chonker],
        .slinger: [.mobber, .chonker, .brawler],
        .chonker: [.slinger, .whomper, .brawler],
        .whomper: [.slinger, .mobber, .brawler],
        .brawler: [.chonker, .slinger, .whomper],
    ]

    static func chooseOpponentRound1(_ state: Round1DeploymentState) throws -> DeploySquadInput {
        if state.phase != .deploying || state.activeSide != .red {
            throw EngineError.invalidDeployment("Cannot compute opponent Round 1 deployment when it is not RED turn.")
        }
        let available = Deployment.availableDeployZones(state: state, side: .red)
        if available.isEmpty {
            throw EngineError.invalidDeployment("No available RED deployment zones remaining.")
        }

        let blueSquads = Deployment.squads(for: .blue, state: state)
        let latestBlue = blueSquads.last
        let reactionSalt = latestBlue.map {
            "\($0.bonkerId.rawValue)@\($0.deployZone.col),\($0.deployZone.row):\($0.order.rawValue)"
        } ?? "opening"
        var rng = SeededRng(seed: "ai-r1:\(state.matchSeed):turn\(state.turnIndex):\(reactionSalt)")

        let bonkerId = pickCounterBonker(state: state, latestBlue: latestBlue, rng: &rng)
        let deployZone = pickDeployZone(available: available, bonkerId: bonkerId, latestBlue: latestBlue, arena: state.arena, rng: &rng)
        let rawPath = buildAiRawPath(arena: state.arena, origin: deployZone, bonkerId: bonkerId, latestBlue: latestBlue, rng: &rng)
        let order = pickAiOrder(bonkerId: bonkerId, state: state, rng: &rng)
        return DeploySquadInput(side: .red, bonkerId: bonkerId, deployZone: deployZone, rawPath: rawPath, order: order)
    }

    static func applyOpponentTurn(_ state: Round1DeploymentState) throws -> Round1DeploymentState {
        try Deployment.commit(state, input: try chooseOpponentRound1(state))
    }

    private static func pickCounterBonker(state: Round1DeploymentState, latestBlue: DeployedSquad?, rng: inout SeededRng) -> BonkerId {
        let alreadyUsed = Set(Deployment.squads(for: .red, state: state).map(\.bonkerId))
        var bestId = state.redDeck[0]
        var bestScore = -Double.infinity
        let preferredClasses = latestBlue.map { preferredCounterClasses[BonkerRoster.definition(for: $0.bonkerId).classId]! } ?? [.brawler, .chonker, .slinger]

        for bonkerId in state.redDeck.ids {
            let def = BonkerRoster.definition(for: bonkerId)
            var score = rng.next() * 0.45
            if let prefIdx = preferredClasses.firstIndex(of: def.classId) {
                if prefIdx == 0 { score += 2.2 }
                else if prefIdx == 1 { score += 1.4 }
                else if prefIdx == 2 { score += 0.8 }
            }
            if !alreadyUsed.contains(bonkerId) { score += 0.85 }
            let redSquads = Deployment.squads(for: .red, state: state)
            let hasFrontline = redSquads.contains { BonkerRoster.definition(for: $0.bonkerId).orderCategory == .melee }
            if redSquads.count >= 1 && !hasFrontline && def.orderCategory == .melee {
                score += 1.1
            }
            if score > bestScore {
                bestScore = score
                bestId = bonkerId
            }
        }
        return bestId
    }

    private static func squadTargetCol(_ squad: DeployedSquad) -> Double {
        squad.waypoints.last?.col ?? (Double(squad.deployZone.col) + 0.5)
    }

    private static func pickDeployZone(available: [GridCoord], bonkerId: BonkerId, latestBlue: DeployedSquad?, arena: StitchedArena, rng: inout SeededRng) -> GridCoord {
        let def = BonkerRoster.definition(for: bonkerId)
        let blueCol = latestBlue.map(squadTargetCol) ?? 4.5
        var bestZone = available[0]
        var bestScore = -Double.infinity

        for zone in available {
            var score = rng.next() * 0.35
            let colDiff = abs(Double(zone.col) + 0.5 - blueCol)
            let isForwardZone = zone.row > 1

            if def.classId == .chonker || def.classId == .brawler || def.classId == .whomper {
                score += max(0, 4 - colDiff) * 0.65
                if isForwardZone { score += 0.9 }
            } else if def.classId == .mobber {
                score += colDiff >= 2.5 ? 1.2 : 0.4
                if isForwardZone { score += 0.7 }
            } else {
                score += !isForwardZone ? 1.1 : 0.25
                score += max(0, 4 - colDiff) * 0.35
            }

            if score > bestScore {
                bestScore = score
                bestZone = zone
            }
        }
        return bestZone
    }

    private static func buildAiRawPath(arena: StitchedArena, origin: GridCoord, bonkerId: BonkerId, latestBlue: DeployedSquad?, rng: inout SeededRng) -> [ArenaPoint] {
        let def = BonkerRoster.definition(for: bonkerId)
        let start = PathSmoothing.tileCenter(origin)
        let blueCol = latestBlue.map(squadTargetCol) ?? 4.5

        var gateCol = MapConstants.connectorGateCols[1]
        if def.classId == .mobber {
            let flankCandidates = MapConstants.connectorGateCols.sorted { abs(Double($0) - blueCol) > abs(Double($1) - blueCol) }
            gateCol = rng.chance(0.75) ? flankCandidates[0] : flankCandidates[1]
        } else {
            let desiredCol = def.orderCategory == .ranged ? Double(origin.col) : (Double(origin.col) + blueCol) * 0.5
            gateCol = MapConstants.connectorGateCols.reduce(MapConstants.connectorGateCols[0]) { best, c in
                abs(Double(c) - desiredCol) < abs(Double(best) - desiredCol) ? c : best
            }
        }

        let redSeamRow = arena.seamSplitRow - 1
        let blueSeamRow = arena.seamSplitRow

        if def.orderCategory == .ranged {
            let stepForward = rng.pick([3.5, 4.5])
            let midRow = min(Double(redSeamRow) - 1.5, start.row + stepForward)
            let anchorCol = max(1.2, min(Double(arena.width) - 1.2, (Double(origin.col) + Double(gateCol)) * 0.5 + 0.5 + (rng.next() - 0.5) * 0.6))
            return [start, ArenaPoint(col: anchorCol, row: midRow)]
        }

        let goalRow = min(Double(blueSeamRow) + 1.5, start.row + (PathSmoothing.maxPathTiles - 0.4))
        let targetCol: Double
        if def.classId == .mobber {
            targetCol = max(1.2, min(Double(arena.width) - 1.2, Double(gateCol) + 0.5))
        } else {
            targetCol = max(1.2, min(Double(arena.width) - 1.2, Double(gateCol) + 0.5 + (rng.next() - 0.5) * 1.1))
        }
        return [
            start,
            ArenaPoint(col: (start.col + targetCol) * 0.5, row: (start.row + goalRow) * 0.5),
            ArenaPoint(col: targetCol, row: goalRow),
        ]
    }

    private static func pickAiOrder(bonkerId: BonkerId, state: Round1DeploymentState, rng: inout SeededRng) -> TroopOrderId {
        let def = BonkerRoster.definition(for: bonkerId)
        let redHasRanged = Deployment.squads(for: .red, state: state).contains {
            BonkerRoster.definition(for: $0.bonkerId).orderCategory == .ranged
        }
        if def.orderCategory == .melee {
            if def.classId == .chonker {
                return redHasRanged || rng.chance(0.65) ? .supportive : .neutral
            }
            if def.classId == .mobber {
                return rng.chance(0.7) ? .aggressive : .neutral
            }
            if def.classId == .whomper {
                return rng.chance(0.6) ? .aggressive : .neutral
            }
            return rng.pick([.aggressive, .neutral, .supportive])
        }
        return rng.pick([.steady, .burst, .hold])
    }
}
