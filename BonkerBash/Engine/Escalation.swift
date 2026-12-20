import Foundation

nonisolated enum ChaosOfferKind: String, Sendable {
    case newTroop = "new-troop"
    case upgradeTroop = "upgrade-troop"
    case doubleTroop = "double-troop"
}

nonisolated enum ChaosOfferRarity: String, Sendable {
    case common, rare, epic
}

nonisolated struct ChaosOffer: Equatable, Sendable {
    var id: String
    var kind: ChaosOfferKind
    var rarity: ChaosOfferRarity
    var bonkerId: BonkerId
    var title: String
    var badge: String
    var description: String
    var fromTier: SquadTier?
    var toTier: SquadTier?
    var grantTier: SquadTier?
    var affectedSquadCount: Int?
    var totalUnitsBefore: Int?
    var totalUnitsAfter: Int?
}

nonisolated struct NewDeployPointOption: Equatable, Sendable {
    var id: String
    var coord: GridCoord
    var title: String
    var subtitle: String
    var laneLabel: String
}

nonisolated struct EscalationDraftSelection: Equatable, Sendable {
    var offerId: String
    var order: TroopOrderId?
    var deployZone: GridCoord?
    var rawPath: [ArenaPoint]?
}

nonisolated struct AppliedEscalationSummary: Equatable, Sendable {
    var side: ArenaSide
    var round: Int
    var offerKind: ChaosOfferKind
    var bonkerId: BonkerId
    var title: String
    var detail: String
    var affectedSquadIds: [String]
}

nonisolated struct EscalationApplyResult: Equatable, Sendable {
    var squads: [MatchSquad]
    var sideTroopTiers: [BonkerId: SquadTier]
    var customBlueDeployZones: [GridCoord]
    var customRedDeployZones: [GridCoord]
    var summary: AppliedEscalationSummary
}

nonisolated enum Escalation {
    static let newDeployPointRound = 5

    static func createInitialTroopTiers() -> [BonkerId: SquadTier] {
        Dictionary(uniqueKeysWithValues: BonkerId.allCases.map { ($0, SquadTier.one) })
    }

    static func picksForSide(lostLastRound: Bool) -> Int {
        lostLastRound ? 3 : 2
    }

    static func allDeployZones(arena: StitchedArena, customZones: [GridCoord], side: ArenaSide) -> [GridCoord] {
        let base = side == .blue ? arena.blueDeployZones : arena.redDeployZones
        var seen = Set<String>()
        var out: [GridCoord] = []
        for dz in base + customZones {
            let k = Pathfinding.coordKey(dz.col, dz.row)
            if !seen.contains(k) {
                seen.insert(k)
                out.append(dz)
            }
        }
        return out
    }

    static func validNewDeployPointTiles(arena: StitchedArena, customZones: [GridCoord], side: ArenaSide) -> [GridCoord] {
        let existing = Set(allDeployZones(arena: arena, customZones: customZones, side: side).map { Pathfinding.coordKey($0.col, $0.row) })
        let minRow = side == .blue ? arena.seamSplitRow + 1 : 0
        let maxRow = side == .blue ? arena.height - 1 : arena.seamSplitRow - 2
        var out: [GridCoord] = []
        for row in minRow...maxRow {
            for col in 0..<arena.width {
                let cell = arena.cells[row][col]
                if !cell.walkable || cell.isConnectorGate { continue }
                if existing.contains(Pathfinding.coordKey(col, row)) { continue }
                out.append(GridCoord(col: col, row: row))
            }
        }
        return out
    }

    static func generateNewDeployPointOptions(matchSeed: String, arena: StitchedArena, customZones: [GridCoord], side: ArenaSide) -> [NewDeployPointOption] {
        let validTiles = validNewDeployPointTiles(arena: arena, customZones: customZones, side: side)
        if validTiles.isEmpty { return [] }
        var rng = SeededRng(seed: "new-dp-opts:\(matchSeed):\(side.rawValue):\(customZones.count)")
        let existingZones = allDeployZones(arena: arena, customZones: customZones, side: side)
        let depthTargets = rng.shuffle([0.84, 0.52, 0.22])
        var chosenCoords: [GridCoord] = []
        var chosenKeys = Set<String>()

        func scoreTile(_ tile: GridCoord, targetDepth: Double) -> Double {
            let depth = depthRatio(arena: arena, side: side, row: tile.row)
            let depthScore = 1.6 - abs(depth - targetDepth) * 2.2
            var minExistingDist = Double.infinity
            for dz in existingZones {
                minExistingDist = min(minExistingDist, hypot(Double(tile.col - dz.col), Double(tile.row - dz.row)))
            }
            let existingSpacing = min(3.5, minExistingDist) * 0.45
            var minChosenDist = 4.0
            for prev in chosenCoords {
                minChosenDist = min(minChosenDist, hypot(Double(tile.col - prev.col), Double(tile.row - prev.row)))
            }
            let optionSpacing = minChosenDist < 2.2 ? -2.0 : min(4.0, minChosenDist) * 0.35
            var walkableNeighbors = 0
            for (dc, dr) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
                let nc = tile.col + dc
                let nr = tile.row + dr
                if nc >= 0 && nc < arena.width && nr >= 0 && nr < arena.height && arena.cells[nr][nc].walkable {
                    walkableNeighbors += 1
                }
            }
            return depthScore + existingSpacing + optionSpacing + Double(walkableNeighbors) * 0.25 + rng.next() * 0.35
        }

        for lane in 0...2 {
            let laneTiles = validTiles.filter { laneBucket($0.col) == lane && !chosenKeys.contains(Pathfinding.coordKey($0.col, $0.row)) }
            if laneTiles.isEmpty { continue }
            var bestTile = laneTiles[0]
            var bestScore = -Double.infinity
            for tile in laneTiles {
                let s = scoreTile(tile, targetDepth: depthTargets[lane])
                if s > bestScore {
                    bestScore = s
                    bestTile = tile
                }
            }
            chosenCoords.append(bestTile)
            chosenKeys.insert(Pathfinding.coordKey(bestTile.col, bestTile.row))
        }

        while chosenCoords.count < 3 && chosenCoords.count < validTiles.count {
            var bestTile: GridCoord?
            var bestScore = -Double.infinity
            for tile in validTiles {
                if chosenKeys.contains(Pathfinding.coordKey(tile.col, tile.row)) { continue }
                let s = scoreTile(tile, targetDepth: 0.55)
                if s > bestScore {
                    bestScore = s
                    bestTile = tile
                }
            }
            guard let bestTile else { break }
            chosenCoords.append(bestTile)
            chosenKeys.insert(Pathfinding.coordKey(bestTile.col, bestTile.row))
        }

        return chosenCoords.enumerated().map { idx, coord in
            let lane = laneBucket(coord.col)
            let depth = depthRatio(arena: arena, side: side, row: coord.row)
            let desc = describeDeployPoint(lane: lane, depthRatio: depth)
            return NewDeployPointOption(
                id: "dp-\(side.rawValue)-\(idx + 1)-\(coord.col)-\(coord.row)",
                coord: coord,
                title: desc.title,
                subtitle: desc.subtitle,
                laneLabel: desc.laneLabel
            )
        }
    }

    static func generateChaosOffers(
        matchSeed: String,
        round: Int,
        side: ArenaSide,
        sideDeck: SquadTuple,
        sideSquads: [MatchSquad],
        sideTroopTiers: [BonkerId: SquadTier],
        pickIndex: Int,
        alreadyOfferedDoubleThisRound: Bool = false,
        upgradesPickedThisRound: Int = 0
    ) -> [ChaosOffer] {
        var rng = SeededRng(seed: "chaos-offers:\(matchSeed):r\(round):\(side.rawValue):p\(pickIndex)")
        let idPrefix = "r\(round)-\(side.rawValue)-p\(pickIndex)"

        var uniqueDeck: [BonkerId] = []
        for id in sideDeck.ids where !uniqueDeck.contains(id) {
            uniqueDeck.append(id)
        }

        let deployedIds = uniqueDeck.filter { id in sideSquads.contains { $0.bonkerId == id } }
        let upgradeEligibleIds = deployedIds.filter { (sideTroopTiers[$0] ?? .one) < .three }
        let doubleEligibleIds = deployedIds.filter { id in
            sideSquads.contains { $0.bonkerId == id && $0.unitCount < CombatStatsCatalog.stats(for: id).maxChaosUnits }
        }

        var offers: [ChaosOffer] = []
        var featuredBonkers = Set<BonkerId>()

        if !alreadyOfferedDoubleThisRound && !doubleEligibleIds.isEmpty {
            let doubleChance = round <= 2 ? 0.18 : round <= 5 ? 0.32 : 0.2
            if rng.chance(doubleChance) {
                let bonkerId = rng.pick(doubleEligibleIds)
                let matching = sideSquads.filter { $0.bonkerId == bonkerId }
                offers.append(buildDoubleTroopOffer(idPrefix: idPrefix, bonkerId: bonkerId, matchingSquads: matching))
                featuredBonkers.insert(bonkerId)
            }
        }

        if upgradesPickedThisRound < 2 && !upgradeEligibleIds.isEmpty {
            let upgradeChance = round <= 4 ? 0.45 : round <= 7 ? 0.38 : 0.3
            if rng.chance(upgradeChance) {
                let preferred = upgradeEligibleIds.filter { !featuredBonkers.contains($0) }
                let pool = preferred.isEmpty ? upgradeEligibleIds : preferred
                let bonkerId = rng.pick(pool)
                let fromTier = sideTroopTiers[bonkerId] ?? .one
                let matching = sideSquads.filter { $0.bonkerId == bonkerId }
                offers.append(buildUpgradeTroopOffer(idPrefix: idPrefix, bonkerId: bonkerId, fromTier: fromTier, matchingSquads: matching))
                featuredBonkers.insert(bonkerId)
            }
        }

        let shuffledDeck = rng.shuffle(uniqueDeck)
        let prioritizedNew = shuffledDeck.filter { !featuredBonkers.contains($0) } + shuffledDeck.filter { featuredBonkers.contains($0) }
        var usedNewIds = Set<BonkerId>()
        for bonkerId in prioritizedNew {
            if offers.count >= 3 { break }
            if usedNewIds.contains(bonkerId) { continue }
            usedNewIds.insert(bonkerId)
            offers.append(buildNewTroopOffer(idPrefix: idPrefix, bonkerId: bonkerId, grantTier: sideTroopTiers[bonkerId] ?? .one))
        }
        return rng.shuffle(offers)
    }

    static func applyChaosOffer(
        arena: StitchedArena,
        round: Int,
        side: ArenaSide,
        squads: [MatchSquad],
        sideTroopTiers: [BonkerId: SquadTier],
        customBlueDeployZones: [GridCoord],
        customRedDeployZones: [GridCoord],
        offer: ChaosOffer,
        selection: EscalationDraftSelection
    ) throws -> EscalationApplyResult {
        var nextSquads = squads
        var nextTiers = sideTroopTiers
        var nextBlueCustom = customBlueDeployZones
        var nextRedCustom = customRedDeployZones
        let bonkerId = offer.bonkerId
        let bonker = BonkerRoster.definition(for: bonkerId)

        if offer.kind == .newTroop {
            let order = selection.order ?? safeDefaultOrder(bonkerId)
            if !TroopOrders.isValid(bonkerId: bonkerId, order: order) {
                throw EngineError.invalidEscalation("Invalid order \"\(order.rawValue)\" for \(bonker.name) (\(bonker.orderCategory.rawValue)).")
            }
            guard let targetZone = selection.deployZone else {
                throw EngineError.invalidEscalation("new-troop offer for \(bonker.name) requires a target deploy zone.")
            }
            let sideCustom = side == .blue ? nextBlueCustom : nextRedCustom
            let allZones = allDeployZones(arena: arena, customZones: sideCustom, side: side)
            if !allZones.contains(where: { $0.col == targetZone.col && $0.row == targetZone.row }) {
                throw EngineError.invalidEscalation("Tile (\(targetZone.col), \(targetZone.row)) is not a valid \(side.rawValue.uppercased()) deploy zone.")
            }
            let smoothed = PathSmoothing.smoothAndSnapPath(
                arena: arena,
                origin: targetZone,
                rawPoints: selection.rawPath ?? [],
                side: side,
                orderCategory: bonker.orderCategory
            )
            let sideCount = nextSquads.filter { $0.side == side }.count
            let tier = nextTiers[bonkerId] ?? offer.grantTier ?? .one
            let newId = "r\(round)-\(side.rawValue)-\(sideCount + 1)"
            let newSquad = MatchSquad(
                id: newId,
                side: side,
                squadIndex: sideCount + 1,
                placedRound: round,
                bonkerId: bonkerId,
                unitCount: bonker.baseSquadSize,
                tier: tier,
                deployZone: targetZone,
                waypoints: smoothed.waypoints,
                routedPath: smoothed.routedPath,
                pathLengthTiles: smoothed.pathLengthTiles,
                pathFollowPolicy: Deployment.defaultPathFollowPolicy,
                order: order,
                bonusHpMult: 1
            )
            nextSquads.append(newSquad)
            return EscalationApplyResult(
                squads: nextSquads,
                sideTroopTiers: nextTiers,
                customBlueDeployZones: nextBlueCustom,
                customRedDeployZones: nextRedCustom,
                summary: AppliedEscalationSummary(
                    side: side,
                    round: round,
                    offerKind: .newTroop,
                    bonkerId: bonkerId,
                    title: offer.title,
                    detail: "Deployed \(bonker.name) (\(CombatStatsCatalog.tierScaling[tier]!.stars) ×\(newSquad.unitCount))",
                    affectedSquadIds: [newId]
                )
            )
        }

        if offer.kind == .upgradeTroop {
            let currentTier = nextTiers[bonkerId] ?? .one
            guard let nextTier = currentTier.next else {
                throw EngineError.invalidEscalation("\(bonker.name) is already at max Tier 3.")
            }
            nextTiers[bonkerId] = nextTier
            var affected: [String] = []
            for i in nextSquads.indices {
                if nextSquads[i].side == side && nextSquads[i].bonkerId == bonkerId {
                    nextSquads[i].tier = nextTier
                    affected.append(nextSquads[i].id)
                }
            }
            if affected.isEmpty {
                throw EngineError.invalidEscalation("No deployed \(bonker.name) squads found for \(side.rawValue) to upgrade.")
            }
            return EscalationApplyResult(
                squads: nextSquads,
                sideTroopTiers: nextTiers,
                customBlueDeployZones: nextBlueCustom,
                customRedDeployZones: nextRedCustom,
                summary: AppliedEscalationSummary(
                    side: side,
                    round: round,
                    offerKind: .upgradeTroop,
                    bonkerId: bonkerId,
                    title: offer.title,
                    detail: "Promoted all \(affected.count) \(bonker.name) \(affected.count == 1 ? "squad" : "squads") to \(CombatStatsCatalog.tierScaling[nextTier]!.label) \(CombatStatsCatalog.tierScaling[nextTier]!.stars)",
                    affectedSquadIds: affected
                )
            )
        }

        var affected: [String] = []
        var totalBefore = 0
        var totalAfter = 0
        var anyOverflow = false
        for i in nextSquads.indices {
            if nextSquads[i].side != side || nextSquads[i].bonkerId != bonkerId { continue }
            let res = reinforceUnitCount(bonkerId: bonkerId, currentCount: nextSquads[i].unitCount, addCount: nextSquads[i].unitCount, currentHpMult: nextSquads[i].bonusHpMult)
            totalBefore += nextSquads[i].unitCount
            totalAfter += res.unitCount
            if res.overflowConverted { anyOverflow = true }
            nextSquads[i].unitCount = res.unitCount
            nextSquads[i].bonusHpMult = res.bonusHpMult
            affected.append(nextSquads[i].id)
        }
        if affected.isEmpty {
            throw EngineError.invalidEscalation("No deployed \(bonker.name) squads found for \(side.rawValue) to double.")
        }
        return EscalationApplyResult(
            squads: nextSquads,
            sideTroopTiers: nextTiers,
            customBlueDeployZones: nextBlueCustom,
            customRedDeployZones: nextRedCustom,
            summary: AppliedEscalationSummary(
                side: side,
                round: round,
                offerKind: .doubleTroop,
                bonkerId: bonkerId,
                title: offer.title,
                detail: anyOverflow
                    ? "2× \(bonker.name) across \(affected.count) \(affected.count == 1 ? "point" : "points"): ×\(totalBefore) → ×\(totalAfter) + HP Surge!"
                    : "Doubled all \(bonker.name) across \(affected.count) \(affected.count == 1 ? "point" : "points"): ×\(totalBefore) → ×\(totalAfter)",
                affectedSquadIds: affected
            )
        )
    }

    static func updateSquadOrderAndPath(arena: StitchedArena, squads: [MatchSquad], squadId: String, order: TroopOrderId?, rawPath: [ArenaPoint]?) -> [MatchSquad] {
        squads.map { sq in
            guard sq.id == squadId else { return sq }
            var next = sq
            if let order, TroopOrders.isValid(bonkerId: sq.bonkerId, order: order) {
                next.order = order
            }
            if let rawPath {
                let smoothed = PathSmoothing.smoothAndSnapPath(
                    arena: arena,
                    origin: sq.deployZone,
                    rawPoints: rawPath,
                    side: sq.side,
                    orderCategory: BonkerRoster.definition(for: sq.bonkerId).orderCategory
                )
                next.waypoints = smoothed.waypoints
                next.routedPath = smoothed.routedPath
                next.pathLengthTiles = smoothed.pathLengthTiles
            }
            return next
        }
    }

    private static func laneBucket(_ col: Int) -> Int {
        if col <= 2 { return 0 }
        if col <= 5 { return 1 }
        return 2
    }

    private static func depthRatio(arena: StitchedArena, side: ArenaSide, row: Int) -> Double {
        let minRow = side == .blue ? arena.seamSplitRow + 1 : 0
        let maxRow = side == .blue ? arena.height - 1 : arena.seamSplitRow - 2
        let span = Double(max(1, maxRow - minRow))
        return side == .blue ? Double(maxRow - row) / span : Double(row - minRow) / span
    }

    private static func describeDeployPoint(lane: Int, depthRatio: Double) -> (title: String, subtitle: String, laneLabel: String) {
        let laneLabel = lane == 0 ? "LEFT LANE" : lane == 1 ? "MID LANE" : "RIGHT LANE"
        if depthRatio >= 0.68 {
            if lane == 0 { return ("Left Flank", "Forward left drop ring right beside the left push.", laneLabel) }
            if lane == 1 { return ("Mid Bridge", "Aggressive center staging ring close to the midline clash.", laneLabel) }
            return ("Right Flank", "Forward right drop ring built for fast pressure.", laneLabel)
        }
        if depthRatio >= 0.35 {
            if lane == 0 { return ("Left Advance", "Balanced left-lane staging ring with clean flank routes.", laneLabel) }
            if lane == 1 { return ("Center Advance", "Flexible midfield staging ring able to reinforce any lane.", laneLabel) }
            return ("Right Advance", "Balanced right-lane staging ring with clean flank routes.", laneLabel)
        }
        if lane == 0 { return ("Left Anchor", "Protected left backline ring for safe ranged or reserve drops.", laneLabel) }
        if lane == 1 { return ("Mid Anchor", "Protected center pocket behind your frontline.", laneLabel) }
        return ("Right Anchor", "Protected right backline ring for safe ranged or reserve drops.", laneLabel)
    }

    private static func reinforceUnitCount(bonkerId: BonkerId, currentCount: Int, addCount: Int, currentHpMult: Double) -> (unitCount: Int, bonusHpMult: Double, overflowConverted: Bool) {
        let cap = CombatStatsCatalog.stats(for: bonkerId).maxChaosUnits
        let desired = currentCount + addCount
        if desired <= cap {
            return (desired, currentHpMult, false)
        }
        let overflowRatio = Double(desired - cap) / Double(max(1, cap))
        let nextMult = (currentHpMult * (1 + min(0.4, 0.14 + overflowRatio * 0.25)) * 100).rounded() / 100
        return (cap, nextMult, true)
    }

    private static func safeDefaultOrder(_ bonkerId: BonkerId) -> TroopOrderId {
        let bonker = BonkerRoster.definition(for: bonkerId)
        if bonker.orderCategory == .ranged { return .steady }
        switch bonker.classId {
        case .chonker: return .supportive
        case .mobber: return .aggressive
        default: return .neutral
        }
    }

    private static func buildNewTroopOffer(idPrefix: String, bonkerId: BonkerId, grantTier: SquadTier) -> ChaosOffer {
        let bonker = BonkerRoster.definition(for: bonkerId)
        let tierInfo = CombatStatsCatalog.tierScaling[grantTier]!
        return ChaosOffer(
            id: "\(idPrefix)-new-\(bonkerId.rawValue)",
            kind: .newTroop,
            rarity: .common,
            bonkerId: bonkerId,
            title: "Deploy \(bonker.name)",
            badge: grantTier > .one ? "NEW \(tierInfo.stars)" : "NEW TROOP",
            description: "Deploy a fresh \(tierInfo.label) \(bonker.name) squad (×\(bonker.baseSquadSize)) at any of your deploy points.",
            grantTier: grantTier
        )
    }

    private static func buildUpgradeTroopOffer(idPrefix: String, bonkerId: BonkerId, fromTier: SquadTier, matchingSquads: [MatchSquad]) -> ChaosOffer {
        let bonker = BonkerRoster.definition(for: bonkerId)
        let toTier: SquadTier = fromTier == .one ? .two : .three
        let fromInfo = CombatStatsCatalog.tierScaling[fromTier]!
        let toInfo = CombatStatsCatalog.tierScaling[toTier]!
        return ChaosOffer(
            id: "\(idPrefix)-upg-\(bonkerId.rawValue)",
            kind: .upgradeTroop,
            rarity: .rare,
            bonkerId: bonkerId,
            title: "Upgrade \(bonker.name) \(fromInfo.stars)→\(toInfo.stars)",
            badge: "TIER \(toTier.rawValue)",
            description: "Promote ALL \(bonker.name) squads (\(matchingSquads.count) deployed) and future \(bonker.name) drops to \(toInfo.label) (\(toInfo.hpMult)× HP, \(toInfo.dmgMult)× DMG).",
            fromTier: fromTier,
            toTier: toTier,
            affectedSquadCount: matchingSquads.count
        )
    }

    private static func buildDoubleTroopOffer(idPrefix: String, bonkerId: BonkerId, matchingSquads: [MatchSquad]) -> ChaosOffer {
        let bonker = BonkerRoster.definition(for: bonkerId)
        var totalBefore = 0
        var totalAfter = 0
        for sq in matchingSquads {
            totalBefore += sq.unitCount
            totalAfter += reinforceUnitCount(bonkerId: bonkerId, currentCount: sq.unitCount, addCount: sq.unitCount, currentHpMult: sq.bonusHpMult).unitCount
        }
        return ChaosOffer(
            id: "\(idPrefix)-dbl-\(bonkerId.rawValue)",
            kind: .doubleTroop,
            rarity: .epic,
            bonkerId: bonkerId,
            title: "2× All \(bonker.name)",
            badge: "2× TROOPS",
            description: "Double every deployed \(bonker.name) squad independently (\(totalBefore) → \(totalAfter) units across \(matchingSquads.count) \(matchingSquads.count == 1 ? "point" : "points")). Overflow converts to bonus HP.",
            affectedSquadCount: matchingSquads.count,
            totalUnitsBefore: totalBefore,
            totalUnitsAfter: totalAfter
        )
    }
}
