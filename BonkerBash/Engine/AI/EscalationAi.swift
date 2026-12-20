import Foundation

nonisolated enum EscalationAi {
    static func chooseOpponentNewDeployPoint(matchSeed: String, arena: StitchedArena, squads: [MatchSquad], options: [NewDeployPointOption]) -> NewDeployPointOption {
        var rng = SeededRng(seed: "ai-dp:\(matchSeed):\(squads.count)")
        let redSquads = squads.filter { $0.side == .red }
        let blueSquads = squads.filter { $0.side == .blue }
        let hasRanged = redSquads.contains { BonkerRoster.definition(for: $0.bonkerId).orderCategory == .ranged }
        let avgBlueCol = blueSquads.isEmpty ? 4.0 : blueSquads.reduce(0.0) { $0 + Double($1.deployZone.col) } / Double(blueSquads.count)

        var best = options[0]
        var bestScore = -Double.infinity
        for opt in options {
            var score = rng.next() * 0.5
            let isForward = opt.coord.row >= arena.seamSplitRow - 3
            if isForward { score += 0.9 }
            if !isForward && hasRanged { score += 0.45 }
            let colDiff = abs(Double(opt.coord.col) - avgBlueCol)
            score += colDiff <= 2.5 ? 0.7 : 0.4
            if score > bestScore {
                bestScore = score
                best = opt
            }
        }
        return best
    }

    static func chooseOpponentEscalation(
        matchSeed: String,
        round: Int,
        pickIndex: Int,
        arena: StitchedArena,
        squads: [MatchSquad],
        customRedDeployZones: [GridCoord],
        offers: [ChaosOffer],
        lastOutcome: CombatRoundOutcome?
    ) -> (offer: ChaosOffer, selection: EscalationDraftSelection) {
        var rng = SeededRng(seed: "ai-esc:\(matchSeed):r\(round):p\(pickIndex):\(squads.count)")
        let redSquads = squads.filter { $0.side == .red }
        let blueSquads = squads.filter { $0.side == .blue }
        let blueTotalUnits = blueSquads.reduce(0) { $0 + $1.unitCount }
        let redLostLastRound = lastOutcome?.winner == .blue

        var bestOffer = offers[0]
        var bestOfferScore = -Double.infinity
        for offer in offers {
            var score = rng.next() * 0.55
            let def = BonkerRoster.definition(for: offer.bonkerId)
            if offer.kind == .doubleTroop {
                let gained = max(0, (offer.totalUnitsAfter ?? 0) - (offer.totalUnitsBefore ?? 0))
                score += 2.6 + min(2.0, Double(gained) * 0.28) + Double(offer.affectedSquadCount ?? 1) * 0.45
                if redLostLastRound { score += 0.4 }
            } else if offer.kind == .upgradeTroop {
                let crownBonus = offer.toTier == .three ? 0.8 : 0.3
                score += 2.0 + Double(offer.affectedSquadCount ?? 1) * 0.55 + crownBonus
            } else {
                score += redSquads.count < 5 ? 2.15 : 1.55
                if (offer.grantTier ?? .one) >= .two { score += 0.55 }
                if blueTotalUnits >= 12 && def.classId == .whomper { score += 1.25 }
                if redSquads.allSatisfy({ $0.bonkerId != offer.bonkerId }) { score += 0.65 }
                if def.orderCategory == .melee && redSquads.filter({ BonkerRoster.definition(for: $0.bonkerId).orderCategory == .melee }).count < 2 {
                    score += 0.8
                }
            }
            if score > bestOfferScore {
                bestOfferScore = score
                bestOffer = offer
            }
        }

        if bestOffer.kind == .newTroop {
            let bonkerId = bestOffer.bonkerId
            let order = pickRedOrder(bonkerId: bonkerId, rng: &rng)
            let allZones = Escalation.allDeployZones(arena: arena, customZones: customRedDeployZones, side: .red)
            let isMelee = BonkerRoster.definition(for: bonkerId).orderCategory == .melee
            let sortedZones = allZones.sorted { isMelee ? $0.row > $1.row : $0.row < $1.row }
            let chosenZone = sortedZones[Int(floor(rng.next() * Double(min(3, sortedZones.count))))]
            return (
                bestOffer,
                EscalationDraftSelection(
                    offerId: bestOffer.id,
                    order: order,
                    deployZone: chosenZone,
                    rawPath: buildRedPath(arena: arena, origin: chosenZone, bonkerId: bonkerId, blueSquads: blueSquads, rng: &rng)
                )
            )
        }

        return (bestOffer, EscalationDraftSelection(offerId: bestOffer.id))
    }

    private static func buildRedPath(arena: StitchedArena, origin: GridCoord, bonkerId: BonkerId, blueSquads: [MatchSquad], rng: inout SeededRng) -> [ArenaPoint] {
        let def = BonkerRoster.definition(for: bonkerId)
        let start = PathSmoothing.tileCenter(origin)
        let avgBlueCol = blueSquads.isEmpty ? 4.0 : blueSquads.reduce(0.0) { $0 + Double($1.deployZone.col) } / Double(blueSquads.count)
        let gateCol: Int
        if def.classId == .mobber {
            gateCol = MapConstants.connectorGateCols.sorted { abs(Double($0) - avgBlueCol) > abs(Double($1) - avgBlueCol) }[0]
        } else {
            gateCol = MapConstants.connectorGateCols.reduce(MapConstants.connectorGateCols[0]) { best, c in
                abs(c - origin.col) < abs(best - origin.col) ? c : best
            }
        }

        if def.orderCategory == .ranged {
            let stepForward = rng.pick([3.4, 4.4])
            let row = min(Double(arena.seamSplitRow) - 1.2, start.row + stepForward)
            let col = max(1.2, min(Double(arena.width) - 1.2, (Double(origin.col) + Double(gateCol)) * 0.5 + 0.5))
            return [start, ArenaPoint(col: col, row: row)]
        }

        let goalRow = min(Double(arena.seamSplitRow) + 2.2, start.row + (PathSmoothing.maxPathTiles - 0.5))
        let goalCol = max(1.2, min(Double(arena.width) - 1.2, Double(gateCol) + 0.5))
        return [
            start,
            ArenaPoint(col: (start.col + goalCol) * 0.5, row: (start.row + goalRow) * 0.5),
            ArenaPoint(col: goalCol, row: goalRow),
        ]
    }

    private static func pickRedOrder(bonkerId: BonkerId, rng: inout SeededRng) -> TroopOrderId {
        let def = BonkerRoster.definition(for: bonkerId)
        if def.orderCategory == .melee {
            if def.classId == .chonker { return rng.chance(0.65) ? .supportive : .neutral }
            if def.classId == .mobber { return rng.chance(0.75) ? .aggressive : .neutral }
            if def.classId == .whomper { return rng.chance(0.6) ? .aggressive : .neutral }
            return rng.pick([.aggressive, .neutral, .supportive])
        }
        return rng.pick([.steady, .burst, .hold])
    }
}
