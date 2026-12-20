import XCTest
@testable import BonkerBash

final class EngineParityTests: XCTestCase {
    private func buildTestArena(seed: String = "BB-441122", bluePick: Int = 1) -> StitchedArena {
        let draft = MapDraft.lockInBlueHalf(MapDraft.create(matchSeed: seed), blueIndex: bluePick)
        guard let arena = draft.stitchedArena else {
            XCTFail("Expected stitched arena after lock-in")
            fatalError("missing arena")
        }
        return arena
    }

    private func deployRound1(arena: StitchedArena, seed: String, blueDeck: SquadTuple = BonkerRoster.defaultSquad) throws -> Round1DeploymentState {
        var dep = Deployment.createRound1(arena: arena, matchSeed: seed, blueDeck: blueDeck)
        let picks: [(BonkerId, TroopOrderId)] = [(.grumple, .neutral), (.plonker, .supportive), (.pricklet, .steady)]
        for pick in picks {
            let dz = Deployment.availableDeployZones(state: dep, side: .blue)[0]
            dep = try Deployment.commit(dep, input: DeploySquadInput(side: .blue, bonkerId: pick.0, deployZone: dz, rawPath: [], order: pick.1))
            dep = try DeploymentAi.applyOpponentTurn(dep)
        }
        return dep
    }

    private func initMatchAfterRound1(seed: String = "fsm-test-1") throws -> MatchState {
        let arena = buildTestArena(seed: seed, bluePick: 0)
        let dep = try deployRound1(arena: arena, seed: seed)
        return MatchFsm.createFromRound1(matchSeed: seed, arena: arena, blueDeck: dep.blueDeck, redDeck: dep.redDeck, round1Squads: dep.deployedSquads)
    }

    private func fakeOutcome(winner: ArenaSide) -> CombatRoundOutcome {
        CombatRoundOutcome(
            winner: winner,
            reason: "elimination",
            durationSec: 12.5,
            blueSurvivors: winner == .blue ? 3 : 0,
            redSurvivors: winner == .red ? 3 : 0,
            blueTotalUnits: 7,
            redTotalUnits: 7,
            blueHpPct: winner == .blue ? 54 : 0,
            redHpPct: winner == .red ? 54 : 0,
            mvpSquadId: nil,
            mvpBonkerId: .grumple,
            mvpSide: winner,
            mvpDamage: 320
        )
    }

    func testPrngMatchesWebMulberry32Sequence() {
        XCTAssertEqual(SeededRng.hashSeed("BB-424242"), 862_465_306)
        var rng = SeededRng(seed: "BB-424242")
        let expected = [
            0.27974797086790204,
            0.29139634990133345,
            0.6736484079156071,
            0.523962076054886,
            0.4374765094835311,
        ]
        for value in expected {
            XCTAssertEqual(rng.next(), value, accuracy: 1e-15)
        }
    }

    func testHalfMapIsDeterministicAndPortraitSized() {
        let a = HalfMapGenerator.generate(GenerateHalfMapOptions(seed: "BB-424242", side: .blue, openness: .balanced))
        let b = HalfMapGenerator.generate(GenerateHalfMapOptions(seed: "BB-424242", side: .blue, openness: .balanced))
        XCTAssertEqual(a, b)
        XCTAssertEqual(a.width, MapConstants.mapWidth)
        XCTAssertEqual(a.height, MapConstants.halfHeight)
        XCTAssertEqual(a.seamRow, 0)

        let red = HalfMapGenerator.generate(GenerateHalfMapOptions(seed: "BB-424242", side: .red, openness: .balanced))
        XCTAssertEqual(red.seamRow, MapConstants.halfHeight - 1)
        XCTAssertEqual(red.width, 9)
        XCTAssertEqual(red.height, 8)
    }

    func testHalfMapGatesStayOpenOnConnectorColumns() {
        let half = HalfMapGenerator.generate(GenerateHalfMapOptions(seed: "BB-777888", side: .blue, openness: .maze))
        XCTAssertGreaterThan(half.metrics.walkableTiles, 0)
        XCTAssertGreaterThan(half.metrics.wallTiles, 0)
        for gateCol in MapConstants.connectorGateCols {
            let cell = half.cells[half.seamRow][gateCol]
            XCTAssertTrue(cell.isConnectorGate)
            XCTAssertEqual(cell.kind, .ground)
            XCTAssertTrue(cell.walkable)
        }
        let conn = Pathfinding.analyzeHalfConnectivity(
            grid: half.cells,
            deployZones: half.deployZones,
            seamRow: half.seamRow,
            connectorGateCols: half.connectorGateCols
        )
        XCTAssertTrue(conn.connected)
    }

    func testMapDraftStitchesPortraitArenaBlueBottomRedTop() {
        let draft = MapDraft.create(matchSeed: "BB-902100")
        switch MapDraft.publicView(draft) {
        case .selecting(_, let blueOptions, let count, let hidden):
            XCTAssertTrue(hidden)
            XCTAssertEqual(count, 3)
            XCTAssertEqual(Set(blueOptions.map(\.openness)).count, 3)
            for opt in blueOptions {
                XCTAssertEqual(opt.width, 9)
                XCTAssertEqual(opt.height, 8)
            }
        case .revealed:
            XCTFail("Draft should start in selecting")
        }

        let revealed = MapDraft.lockInBlueHalf(draft, blueIndex: 1)
        guard case .revealed(_, _, let arena, let hidden) = MapDraft.publicView(revealed) else {
            return XCTFail("Expected revealed draft")
        }
        XCTAssertFalse(hidden)
        XCTAssertEqual(arena.width, 9)
        XCTAssertEqual(arena.height, 16)
        XCTAssertEqual(arena.seamSplitRow, 8)
        XCTAssertEqual(arena.connectorGateCols, [1, 4, 7])
        XCTAssertTrue(arena.validation.valid)
        XCTAssertEqual(arena.verifiedRoutes.count, 3)

        for row in 0..<8 {
            XCTAssertTrue(arena.cells[row].allSatisfy { $0.side == .red })
        }
        for row in 8..<16 {
            XCTAssertTrue(arena.cells[row].allSatisfy { $0.side == .blue })
        }
        for col in MapConstants.connectorGateCols {
            XCTAssertTrue(arena.cells[7][col].walkable)
            XCTAssertTrue(arena.cells[8][col].walkable)
            XCTAssertTrue(arena.cells[7][col].isConnectorGate)
            XCTAssertTrue(arena.cells[8][col].isConnectorGate)
        }
        XCTAssertTrue(arena.blueDeployZones.allSatisfy { $0.row >= 8 })
        XCTAssertTrue(arena.redDeployZones.allSatisfy { $0.row < 8 })
    }

    func testDraftPairingsAreCompatibleAcrossSeeds() {
        for i in 1...12 {
            let draft = MapDraft.create(matchSeed: "BB-\(100_000 + i * 7919)")
            let report = MapDraft.verifyAllDraftPairings(draft)
            XCTAssertTrue(report.allPairsValid, "Seed \(draft.matchSeed) failures: \(report.failures.joined(separator: " | "))")
            XCTAssertEqual(report.validCount, 9)
        }
    }

    func testPathfindingCrossesPortraitSeam() {
        let blue = HalfMapGenerator.generate(GenerateHalfMapOptions(seed: "EQUAL-MAZE", side: .blue, openness: .maze))
        let red = HalfMapGenerator.generate(GenerateHalfMapOptions(seed: "EQUAL-OPEN", side: .red, openness: .open))
        let arena = ArenaStitcher.stitch(blueHalf: blue, redHalf: red)
        XCTAssertTrue(arena.validation.valid)
        for bDeploy in arena.blueDeployZones {
            for rDeploy in arena.redDeployZones {
                let path = Pathfinding.findShortestPath(arena.cells, start: bDeploy, goal: rDeploy)
                XCTAssertNotNil(path)
                XCTAssertGreaterThan(path!.count, 2)
            }
        }
    }

    func testPathCapAtSixTiles() {
        let arena = buildTestArena(seed: "BB-606060", bluePick: 0)
        let origin = arena.blueDeployZones[1]
        let start = PathSmoothing.tileCenter(origin)
        var stroke: [ArenaPoint] = []
        for i in 0...28 {
            let t = Double(i) / 28.0
            stroke.append(ArenaPoint(col: start.col + sin(t * .pi) * 1.2, row: start.row - t * 13.5))
        }
        let result = PathSmoothing.smoothAndSnapPath(arena: arena, origin: origin, rawPoints: stroke, side: .blue, orderCategory: .melee)
        XCTAssertFalse(result.usedDefaultPath)
        XCTAssertTrue(result.wasClampedToMaxLength)
        XCTAssertLessThanOrEqual(result.pathLengthTiles, PathSmoothing.maxPathTiles)
        XCTAssertLessThanOrEqual(PathSmoothing.computePolylineLength(result.routedPath), PathSmoothing.maxPathTiles + 0.05)
        for wp in result.waypoints {
            XCTAssertTrue(PathSmoothing.isArenaPointWalkable(arena, wp))
        }
    }

    func testDefaultAndSnappedPathsStayWalkable() {
        let arena = buildTestArena(seed: "BB-332211", bluePick: 1)
        let origin = arena.blueDeployZones[0]
        let meleeDefault = PathSmoothing.smoothAndSnapPath(arena: arena, origin: origin, rawPoints: [], side: .blue, orderCategory: .melee)
        XCTAssertTrue(meleeDefault.usedDefaultPath)
        XCTAssertGreaterThanOrEqual(meleeDefault.waypoints.count, 2)
        XCTAssertLessThanOrEqual(meleeDefault.waypoints.count, 4)

        let wall = arena.cells.flatMap { $0 }.first { $0.kind == .wall }
        XCTAssertNotNil(wall)
        let snapped = PathSmoothing.snapPointToWalkable(arena, raw: PathSmoothing.tileCenter(GridCoord(col: wall!.col, row: wall!.row)))
        XCTAssertTrue(snapped.snapped)
        XCTAssertTrue(PathSmoothing.isArenaPointWalkable(arena, snapped.point))
    }

    func testRound1AlternatingDeployment() throws {
        let arena = buildTestArena(seed: "BB-123456", bluePick: 0)
        var state = Deployment.createRound1(arena: arena, matchSeed: "BB-123456", blueDeck: BonkerRoster.defaultSquad)
        XCTAssertEqual(state.activeSide, .blue)

        let bluePicks: [(BonkerId, Int, TroopOrderId)] = [
            (.grumple, 0, .aggressive),
            (.grumple, 1, .neutral),
            (.pricklet, 2, .burst),
        ]
        for i in 0..<Deployment.round1SquadsPerSide {
            XCTAssertEqual(state.activeSide, .blue)
            let pick = bluePicks[i]
            state = try Deployment.commit(
                state,
                input: DeploySquadInput(
                    side: .blue,
                    bonkerId: pick.0,
                    deployZone: arena.blueDeployZones[pick.1],
                    rawPath: [],
                    order: pick.2
                )
            )
            XCTAssertEqual(state.activeSide, .red)
            state = try DeploymentAi.applyOpponentTurn(state)
        }

        XCTAssertEqual(state.turnIndex, Deployment.round1TotalTurns)
        XCTAssertEqual(state.phase, .readyForCombat)
        XCTAssertNil(state.activeSide)
        XCTAssertEqual(Deployment.squads(for: .blue, state: state).count, 3)
        XCTAssertEqual(Deployment.squads(for: .red, state: state).count, 3)
        XCTAssertEqual(
            state.deployedSquads.map { "\($0.turnNumber):\($0.side.rawValue):\($0.squadIndex)" },
            ["1:blue:1", "2:red:1", "3:blue:2", "4:red:2", "5:blue:3", "6:red:3"]
        )
        for squad in state.deployedSquads {
            XCTAssertLessThanOrEqual(squad.pathLengthTiles, PathSmoothing.maxPathTiles)
        }
    }

    func testDeploymentRejectsInvalidInputs() {
        let arena = buildTestArena(seed: "BB-990011", bluePick: 1)
        let state = Deployment.createRound1(arena: arena, matchSeed: "BB-990011", blueDeck: [.grumple, .plonker, .pricklet, .splort])
        XCTAssertFalse(Deployment.validate(state, input: DeploySquadInput(side: .red, bonkerId: state.redDeck[0], deployZone: arena.redDeployZones[0], rawPath: [], order: TroopOrders.defaultOrder(for: state.redDeck[0]))).valid)
        XCTAssertFalse(Deployment.validate(state, input: DeploySquadInput(side: .blue, bonkerId: .bonklet, deployZone: arena.blueDeployZones[0], rawPath: [], order: .aggressive)).valid)
        XCTAssertFalse(Deployment.validate(state, input: DeploySquadInput(side: .blue, bonkerId: .grumple, deployZone: arena.redDeployZones[0], rawPath: [], order: .aggressive)).valid)
        XCTAssertFalse(Deployment.validate(state, input: DeploySquadInput(side: .blue, bonkerId: .grumple, deployZone: arena.blueDeployZones[0], rawPath: [], order: .burst)).valid)
    }

    func testCombatRunsWithoutAbilitiesAndIsDeterministic() throws {
        let arena = buildTestArena(seed: "det-seed-101", bluePick: 0)
        let dep = try deployRound1(arena: arena, seed: "det-seed-101")
        let squads = dep.deployedSquads.map(MatchSquad.fromRound1)
        let simA = CombatSim.runToCompletion(CreateCombatSimOptions(arena: arena, squads: squads, seed: "det-seed-101", round: 1))
        let simB = CombatSim.runToCompletion(CreateCombatSimOptions(arena: arena, squads: squads, seed: "det-seed-101", round: 1))
        XCTAssertNotNil(simA.outcome)
        XCTAssertEqual(simA.outcome, simB.outcome)
        XCTAssertEqual(simA.tickCount, simB.tickCount)
        XCTAssertFalse(simA.vfx.contains { $0.kind.rawValue.contains("ability") })
        XCTAssertFalse(simA.units.contains { $0.animState.rawValue == "ability" })
    }

    func testCombatFightingTrumpsPathing() {
        let arena = buildTestArena(seed: "fight-first-202", bluePick: 0)
        func custom(id: String, side: ArenaSide, bonker: BonkerId, count: Int, zone: GridCoord, order: TroopOrderId, path: [ArenaPoint] = []) -> MatchSquad {
            let smoothed = PathSmoothing.smoothAndSnapPath(
                arena: arena,
                origin: zone,
                rawPoints: path,
                side: side,
                orderCategory: BonkerRoster.definition(for: bonker).orderCategory
            )
            return MatchSquad(
                id: id,
                side: side,
                squadIndex: 1,
                placedRound: 1,
                bonkerId: bonker,
                unitCount: count,
                tier: .one,
                deployZone: zone,
                waypoints: smoothed.waypoints,
                routedPath: smoothed.routedPath,
                pathLengthTiles: smoothed.pathLengthTiles,
                pathFollowPolicy: .combatPriorityThenResume,
                order: order,
                bonusHpMult: 1
            )
        }

        let blueZone = arena.blueDeployZones[0]
        let blue = custom(
            id: "b1",
            side: .blue,
            bonker: .grumple,
            count: 3,
            zone: blueZone,
            order: .aggressive,
            path: [
                PathSmoothing.tileCenter(blueZone),
                ArenaPoint(col: Double(blueZone.col) + 0.5, row: Double(blueZone.row) - 3.0),
            ]
        )
        let redNear = custom(id: "r1", side: .red, bonker: .bonklet, count: 1, zone: GridCoord(col: 1, row: arena.seamSplitRow - 1), order: .neutral)
        let redFar = custom(id: "r2", side: .red, bonker: .pricklet, count: 1, zone: arena.redDeployZones[2], order: .hold)
        let sim = CombatSim.runToCompletion(CreateCombatSimOptions(arena: arena, squads: [blue, redNear, redFar], seed: "fight-first-202", round: 1))
        XCTAssertEqual(sim.outcome?.winner, .blue)
        XCTAssertEqual(sim.outcome?.reason, "elimination")
        XCTAssertEqual(sim.outcome?.redSurvivors, 0)
    }

    func testSplortSpinHitsNeighborsWithoutProjectiles() {
        let arena = buildTestArena(seed: "splort-spin-606", bluePick: 0)
        let center = GridCoord(col: 4, row: arena.seamSplitRow)
        let blue = MatchSquad(
            id: "b-splort", side: .blue, squadIndex: 1, placedRound: 1, bonkerId: .splort, unitCount: 1, tier: .one,
            deployZone: center, waypoints: [], routedPath: [], pathLengthTiles: 0, pathFollowPolicy: .combatPriorityThenResume, order: .aggressive, bonusHpMult: 1
        )
        let red = MatchSquad(
            id: "r-bonklets", side: .red, squadIndex: 1, placedRound: 1, bonkerId: .bonklet, unitCount: 4, tier: .one,
            deployZone: GridCoord(col: 4, row: arena.seamSplitRow - 1), waypoints: [], routedPath: [], pathLengthTiles: 0, pathFollowPolicy: .combatPriorityThenResume, order: .aggressive, bonusHpMult: 1
        )
        let sim = CombatSim.create(CreateCombatSimOptions(arena: arena, squads: [blue, red], seed: "splort-spin-606", round: 1))
        let splort = sim.units.first { $0.bonkerId == .splort }!
        let reds = sim.units.filter { $0.side == .red }
        splort.x = 4.5
        splort.y = Double(arena.seamSplitRow) + 0.5
        splort.attackCooldown = 0
        let offsets = [(1.0, 0.0), (-1.0, 0.0), (0.0, 1.0), (0.0, -1.0)]
        for (idx, unit) in reds.enumerated() {
            unit.x = splort.x + offsets[idx].0
            unit.y = splort.y + offsets[idx].1
            unit.attackCooldown = 5
        }
        CombatSim.step(sim)
        XCTAssertTrue(sim.projectiles.isEmpty)
        XCTAssertEqual(reds.filter { $0.hp < $0.maxHp }.count, 4)
        XCTAssertTrue(sim.vfx.contains { $0.kind == .spinSlash })
    }

    func testEscalationPickCountsAndOfferRules() throws {
        XCTAssertEqual(Escalation.picksForSide(lostLastRound: false), 2)
        XCTAssertEqual(Escalation.picksForSide(lostLastRound: true), 3)

        var matchBlueWin = try initMatchAfterRound1(seed: "comeback-win-seed")
        matchBlueWin = MatchFsm.recordCombatRoundResult(matchBlueWin, outcome: fakeOutcome(winner: .blue))
        matchBlueWin = try MatchFsm.advanceToNextRoundEscalation(matchBlueWin)
        XCTAssertFalse(matchBlueWin.blueComebackBonus)
        XCTAssertEqual(matchBlueWin.bluePicksRemaining, 2)
        XCTAssertEqual(matchBlueWin.recentRedEscalations.count, 3)

        var matchBlueLoss = try initMatchAfterRound1(seed: "comeback-loss-seed")
        matchBlueLoss = MatchFsm.recordCombatRoundResult(matchBlueLoss, outcome: fakeOutcome(winner: .red))
        matchBlueLoss = try MatchFsm.advanceToNextRoundEscalation(matchBlueLoss)
        XCTAssertTrue(matchBlueLoss.blueComebackBonus)
        XCTAssertEqual(matchBlueLoss.bluePicksRemaining, 3)
        XCTAssertEqual(matchBlueLoss.recentRedEscalations.count, 2)

        let match = try initMatchAfterRound1(seed: "offer-rules-seed")
        let blueSquads = match.squads.filter { $0.side == .blue }
        let tiers = Escalation.createInitialTroopTiers()
        var sawDouble = false
        var sawUpgrade = false
        var sawNew = false
        for s in 0..<20 {
            for round in [2, 3, 4, 6, 8] {
                let offers = Escalation.generateChaosOffers(
                    matchSeed: "seed-\(s)",
                    round: round,
                    side: .blue,
                    sideDeck: match.blueDeck,
                    sideSquads: blueSquads,
                    sideTroopTiers: tiers,
                    pickIndex: 0
                )
                XCTAssertEqual(offers.count, 3)
                XCTAssertEqual(Set(offers.map { "\($0.kind.rawValue):\($0.bonkerId.rawValue)" }).count, 3)
                for offer in offers {
                    if offer.kind == .doubleTroop { sawDouble = true }
                    if offer.kind == .upgradeTroop { sawUpgrade = true }
                    if offer.kind == .newTroop { sawNew = true }
                }
            }
        }
        XCTAssertTrue(sawDouble)
        XCTAssertTrue(sawUpgrade)
        XCTAssertTrue(sawNew)
    }

    func testMatchEndsAtFirstToFourOrRoundNine() throws {
        var match = try initMatchAfterRound1(seed: "full-match-seed-99")
        var guardCount = 0
        while match.phase != .matchEnd && guardCount < 45 {
            guardCount += 1
            if match.phase == .combat {
                let sim = CombatSim.runToCompletion(
                    CreateCombatSimOptions(
                        arena: match.arena,
                        squads: match.squads,
                        seed: match.matchSeed,
                        round: match.round,
                        isSuddenDeath: match.round >= 9
                    )
                )
                match = MatchFsm.recordCombatRoundResult(match, outcome: sim.outcome!, currentPlayerTrophies: 120)
            } else if match.phase == .roundResult {
                match = try MatchFsm.advanceToNextRoundEscalation(match)
            } else if match.phase == .escalationDraft {
                if let first = match.pendingDeployPointChoices.first {
                    match = try MatchFsm.commitBlueNewDeployPoint(match, coord: first.coord)
                }
                while match.bluePicksRemaining > 0 {
                    let offer = match.blueOffers[0]
                    let zones = Escalation.allDeployZones(arena: match.arena, customZones: match.customBlueDeployZones, side: .blue)
                    let order: TroopOrderId = BonkerRoster.definition(for: offer.bonkerId).orderCategory == .ranged ? .steady : .neutral
                    match = try MatchFsm.commitBlueEscalationPick(
                        match,
                        selection: EscalationDraftSelection(
                            offerId: offer.id,
                            order: offer.kind == .newTroop ? order : nil,
                            deployZone: offer.kind == .newTroop ? zones[0] : nil
                        )
                    )
                }
                match = MatchFsm.startNextCombatRound(match)
            }
        }
        XCTAssertEqual(match.phase, .matchEnd)
        XCTAssertNotNil(match.rewards)
        XCTAssertTrue(match.blueWins >= MatchFsm.winsTarget || match.redWins >= MatchFsm.winsTarget || match.round == MatchFsm.maxRounds)
        XCTAssertGreaterThan(match.rewards!.sparksEarned, 0)
    }

    func testDossiersCoverLegalOrdersWithoutUltimateCopy() {
        for bonker in BonkerRoster.all {
            let dossier = BonkerDossiers.dossier(for: bonker.id)
            XCTAssertGreaterThan(dossier.moves.count, 20)
            XCTAssertGreaterThan(dossier.caution.count, 20)
            XCTAssertFalse(dossier.moves.localizedCaseInsensitiveContains("Fortress Tuck"))
            XCTAssertFalse(dossier.moves.localizedCaseInsensitiveContains("ultimate"))
            for order in TroopOrders.orders(for: bonker.id) {
                let reaction = dossier.reactions[order.id]
                XCTAssertNotNil(reaction, "\(bonker.id) \(order.id)")
                XCTAssertGreaterThan(reaction!.count, 20)
            }
        }
        XCTAssertTrue(TroopOrders.isValid(bonkerId: .grumple, order: .aggressive))
        XCTAssertFalse(TroopOrders.isValid(bonkerId: .grumple, order: .burst))
        XCTAssertTrue(TroopOrders.isValid(bonkerId: .pricklet, order: .hold))
    }
}
