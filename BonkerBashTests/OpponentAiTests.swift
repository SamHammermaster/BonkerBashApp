import XCTest
@testable import BonkerBash

final class OpponentAiTests: XCTestCase {
    private let matchSeed = "BB-424242"

    func testMapHalfDraftHeuristicIsDeterministicAndPrefersReadableRedHalf() {
        let draftA = MapDraft.create(matchSeed: matchSeed)
        let draftB = MapDraft.create(matchSeed: matchSeed)
        XCTAssertEqual(draftA.opponentPickedRedIndex, draftB.opponentPickedRedIndex)
        XCTAssertTrue((0...2).contains(draftA.opponentPickedRedIndex))

        let chosen = draftA.redOptions[draftA.opponentPickedRedIndex]
        XCTAssertEqual(chosen.side, .red)
        XCTAssertEqual(
            MapDraftAi.chooseOpponentRedIndex(matchSeed: matchSeed, redOptions: draftA.redOptions),
            draftA.opponentPickedRedIndex
        )

        var balancedWins = 0
        for i in 0..<24 {
            let seed = "BB-\(300_000 + i * 4177)"
            let draft = MapDraft.create(matchSeed: seed)
            let pick = draft.redOptions[draft.opponentPickedRedIndex]
            if pick.openness == .balanced { balancedWins += 1 }
            XCTAssertEqual(
                MapDraft.create(matchSeed: seed).opponentPickedRedIndex,
                draft.opponentPickedRedIndex
            )
        }
        XCTAssertGreaterThanOrEqual(balancedWins, 12, "Heuristic should usually lock a Balanced Red half")
    }

    func testRound1OpponentDeploymentIsDeterministicAndLegal() throws {
        let runA = try playRound1(seed: matchSeed, bluePick: 1)
        let runB = try playRound1(seed: matchSeed, bluePick: 1)
        XCTAssertEqual(runA.deployedSquads, runB.deployedSquads)
        XCTAssertEqual(runA.phase, .readyForCombat)
        XCTAssertEqual(Deployment.squads(for: .red, state: runA).count, 3)

        for squad in Deployment.squads(for: .red, state: runA) {
            XCTAssertTrue(runA.redDeck.contains(squad.bonkerId))
            XCTAssertTrue(TroopOrders.isValid(bonkerId: squad.bonkerId, order: squad.order))
            XCTAssertLessThanOrEqual(squad.pathLengthTiles, PathSmoothing.maxPathTiles)
            XCTAssertGreaterThanOrEqual(squad.waypoints.count, 2)
            for wp in squad.waypoints {
                XCTAssertTrue(PathSmoothing.isArenaPointWalkable(runA.arena, wp))
            }
        }
    }

    func testShortDeterministicVsAiMatchHeadless() throws {
        let snapshotA = try runShortVsAiMatch(seed: matchSeed, bluePick: 0, rounds: 2)
        let snapshotB = try runShortVsAiMatch(seed: matchSeed, bluePick: 0, rounds: 2)
        XCTAssertEqual(snapshotA, snapshotB)

        XCTAssertEqual(snapshotA.redDraftIndex, MapDraft.create(matchSeed: matchSeed).opponentPickedRedIndex)
        XCTAssertEqual(snapshotA.round1RedSquads.count, 3)
        XCTAssertEqual(snapshotA.roundOutcomes.count, 2)
        XCTAssertGreaterThanOrEqual(snapshotA.redEscalationsAfterRound1, 2)
        XCTAssertFalse(snapshotA.sawAbilityVfx)
        XCTAssertTrue(snapshotA.phase == .combat || snapshotA.phase == .escalationDraft || snapshotA.phase == .matchEnd)
        XCTAssertEqual(snapshotA.blueWins + snapshotA.redWins, 2)
    }

    private struct VsAiMatchSnapshot: Equatable {
        var redDraftIndex: Int
        var arenaId: String
        var round1RedSquads: [String]
        var roundOutcomes: [String]
        var redEscalationsAfterRound1: Int
        var blueWins: Int
        var redWins: Int
        var phase: MatchPhase
        var sawAbilityVfx: Bool
    }

    private func playRound1(seed: String, bluePick: Int) throws -> Round1DeploymentState {
        let draft = MapDraft.lockInBlueHalf(MapDraft.create(matchSeed: seed), blueIndex: bluePick)
        guard let arena = draft.stitchedArena else {
            throw EngineError.invalidMatch("Expected stitched arena after lock-in")
        }
        var dep = Deployment.createRound1(arena: arena, matchSeed: seed, blueDeck: BonkerRoster.defaultSquad)
        let bluePicks: [BonkerId] = [.grumple, .plonker, .pricklet]
        for bonkerId in bluePicks {
            let zone = Deployment.availableDeployZones(state: dep, side: .blue)[0]
            dep = try Deployment.commit(
                dep,
                input: DeploySquadInput(
                    side: .blue,
                    bonkerId: bonkerId,
                    deployZone: zone,
                    rawPath: [],
                    order: TroopOrders.defaultOrder(for: bonkerId)
                )
            )
            let aiMove = try DeploymentAi.chooseOpponentRound1(dep)
            XCTAssertTrue(Deployment.validate(dep, input: aiMove).valid)
            dep = try Deployment.commit(dep, input: aiMove)
        }
        return dep
    }

    private func runShortVsAiMatch(seed: String, bluePick: Int, rounds: Int) throws -> VsAiMatchSnapshot {
        let created = MapDraft.create(matchSeed: seed)
        let locked = MapDraft.lockInBlueHalf(created, blueIndex: bluePick)
        guard let arena = locked.stitchedArena else {
            throw EngineError.invalidMatch("Expected stitched arena after lock-in")
        }

        let dep = try playRound1(seed: seed, bluePick: bluePick)
        var match = MatchFsm.createFromRound1(
            matchSeed: seed,
            arena: arena,
            blueDeck: dep.blueDeck,
            redDeck: dep.redDeck,
            round1Squads: dep.deployedSquads
        )

        var outcomes: [String] = []
        var sawAbilityVfx = false
        var redEscalationsAfterRound1 = 0

        for _ in 0..<rounds {
            XCTAssertEqual(match.phase, .combat)
            let sim = CombatSim.runToCompletion(
                CreateCombatSimOptions(
                    arena: match.arena,
                    squads: match.squads,
                    seed: match.matchSeed,
                    round: match.round
                )
            )
            if sim.vfx.contains(where: { $0.kind.rawValue.localizedCaseInsensitiveContains("ability") }) {
                sawAbilityVfx = true
            }
            guard let outcome = sim.outcome else {
                throw EngineError.invalidMatch("Combat produced no outcome")
            }
            outcomes.append("r\(match.round):\(outcome.winner.rawValue):\(outcome.reason):\(sim.tickCount)")
            match = MatchFsm.recordCombatRoundResult(match, outcome: outcome)
            if match.phase == .matchEnd { break }

            match = try MatchFsm.advanceToNextRoundEscalation(match)
            if match.round == 2 {
                redEscalationsAfterRound1 = match.recentRedEscalations.count
            }
            if let firstPoint = match.pendingDeployPointChoices.first {
                match = try MatchFsm.commitBlueNewDeployPoint(match, coord: firstPoint.coord)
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
                        deployZone: offer.kind == .newTroop ? zones[0] : nil,
                        rawPath: offer.kind == .newTroop ? [] : nil
                    )
                )
            }
            match = MatchFsm.startNextCombatRound(match)
        }

        return VsAiMatchSnapshot(
            redDraftIndex: created.opponentPickedRedIndex,
            arenaId: arena.id,
            round1RedSquads: Deployment.squads(for: .red, state: dep).map {
                "\($0.bonkerId.rawValue)@\($0.deployZone.col),\($0.deployZone.row):\($0.order.rawValue)"
            },
            roundOutcomes: outcomes,
            redEscalationsAfterRound1: redEscalationsAfterRound1,
            blueWins: match.blueWins,
            redWins: match.redWins,
            phase: match.phase,
            sawAbilityVfx: sawAbilityVfx
        )
    }
}
