import XCTest
@testable import BonkerBash

@MainActor
final class EscalationFlowTests: XCTestCase {
    func testWinnerGetsTwoPicksAndLoserGetsThree() throws {
        let flow = try makeEscalationFlow()
        let match = try XCTUnwrap(flow.match)
        let blueLost = match.lastOutcome?.winner == .red
        XCTAssertEqual(match.bluePicksRemaining, blueLost ? 3 : 2)
        XCTAssertEqual(match.blueComebackBonus, blueLost)
        XCTAssertEqual(match.blueOffers.count, 3)
        XCTAssertTrue(match.blueOffers.allSatisfy { [.newTroop, .upgradeTroop, .doubleTroop].contains($0.kind) })
    }

    func testUpgradeOrDoubleAppliesWithoutLeavingTheMapPhase() throws {
        let flow = try makeEscalationFlow()
        let offer = try XCTUnwrap(flow.match?.blueOffers.first(where: { $0.kind != .newTroop }) ?? flow.match?.blueOffers.first)
        if offer.kind == .newTroop {
            flow.chooseEscalationOffer(offer)
            XCTAssertEqual(flow.highlightedOfferId, offer.id)
            flow.chooseEscalationOffer(offer)
            XCTAssertEqual(flow.escalationStageMode, .placeNewTroop)
            let zone = try XCTUnwrap(
                Escalation.allDeployZones(
                    arena: try XCTUnwrap(flow.match?.arena),
                    customZones: flow.match?.customBlueDeployZones ?? [],
                    side: .blue
                ).first
            )
            flow.handleEscalationTap(at: PathSmoothing.tileCenter(zone))
            flow.confirmNewTroopDrop()
        } else {
            let before = flow.match?.squads.filter { $0.side == .blue && $0.bonkerId == offer.bonkerId } ?? []
            flow.chooseEscalationOffer(offer)
            XCTAssertEqual(flow.highlightedOfferId, offer.id)
            flow.confirmHighlightedOffer()
            let after = flow.match?.squads.filter { $0.side == .blue && $0.bonkerId == offer.bonkerId } ?? []
            if offer.kind == .upgradeTroop {
                XCTAssertTrue(after.allSatisfy { $0.tier > (before.first?.tier ?? .one) || $0.tier == .three })
            } else {
                XCTAssertGreaterThanOrEqual(after.reduce(0) { $0 + $1.unitCount }, before.reduce(0) { $0 + $1.unitCount })
            }
        }
        XCTAssertEqual(flow.phase, .escalation)
        XCTAssertNotNil(flow.escalationViewState)
        XCTAssertFalse(flow.escalationViewState?.squads.isEmpty ?? true)
    }

    func testFreePathAndOrderTweaksBetweenRounds() throws {
        let flow = try makeEscalationFlow()
        let squad = try XCTUnwrap(flow.match?.squads.first(where: { $0.side == .blue }))
        flow.selectEscalationSquad(squad.id)
        XCTAssertEqual(flow.selectedEscalationSquadId, squad.id)

        let nextOrder = TroopOrders.orders(for: squad.bonkerId).map(\.id).first(where: { $0 != squad.order })
        if let nextOrder {
            flow.tweakEscalationSquad(order: nextOrder)
            XCTAssertEqual(flow.match?.squads.first(where: { $0.id == squad.id })?.order, nextOrder)
        }

        let origin = PathSmoothing.tileCenter(squad.deployZone)
        let bent = ArenaPoint(col: origin.col + 1.4, row: origin.row - 1.6)
        flow.beginEscalationPathDrag(at: origin)
        flow.continueEscalationPathDrag(at: bent)
        flow.endEscalationPathDrag()
        let tweaked = try XCTUnwrap(flow.match?.squads.first(where: { $0.id == squad.id }))
        XCTAssertGreaterThanOrEqual(tweaked.routedPath.count, 2)
        XCTAssertEqual(flow.phase, .escalation)
    }

    func testHarnessCompletesEscalationAndStartsNextRound() throws {
        let flow = try makeEscalationFlow()
        try flow.completeEscalationForHarness()
        XCTAssertEqual(flow.phase, .versusHandoff)
        XCTAssertEqual(flow.match?.round, 2)
        flow.skipVersusHandoff()
        XCTAssertEqual(flow.phase, .combat)
        XCTAssertEqual(flow.match?.phase, .combat)
        XCTAssertEqual(flow.match?.round, 2)
    }

    private func makeEscalationFlow() throws -> PlayNowFlow {
        let flow = PlayNowFlow(matchSeed: "BB-424242")
        try flow.runHarnessThroughDeploy(bluePick: 0)
        flow.runCombatToCompletionForHarness()
        XCTAssertEqual(flow.phase, .roundResult)
        flow.continueFromRoundResult()
        XCTAssertEqual(flow.phase, .escalation)
        return flow
    }
}
