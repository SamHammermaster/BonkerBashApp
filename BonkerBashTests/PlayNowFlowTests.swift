import XCTest
@testable import BonkerBash

@MainActor
final class PlayNowFlowTests: XCTestCase {
    func testSeededDeckDraftDeployThenDeterministicCombatStep() throws {
        let flow = PlayNowFlow(matchSeed: "BB-424242")
        XCTAssertEqual(flow.phase, .deck)

        flow.selectedDeck = BonkerRoster.defaultSquad.ids
        flow.confirmDeck()
        XCTAssertEqual(flow.phase, .mapDraft)

        flow.previewBlueHalf(0)
        flow.lockArena()
        XCTAssertEqual(flow.phase, .deploying)
        XCTAssertEqual(flow.board?.deployment.blueDeck, BonkerRoster.defaultSquad)

        try flow.autoDeployRound1()
        XCTAssertEqual(flow.board?.deployment.phase, .readyForCombat)
        XCTAssertEqual(flow.phase, .versusHandoff)

        flow.skipVersusHandoff()
        XCTAssertEqual(flow.phase, .combat)
        XCTAssertEqual(flow.match?.phase, .combat)

        let simA = try XCTUnwrap(flow.combatSim)
        flow.stepCombatTicksForHarness(30)
        let snapshotA = combatFingerprint(simA)

        let flowB = PlayNowFlow(matchSeed: "BB-424242")
        try flowB.runHarnessThroughDeploy(bluePick: 0)
        let simB = try XCTUnwrap(flowB.combatSim)
        flowB.stepCombatTicksForHarness(30)
        XCTAssertEqual(combatFingerprint(simB), snapshotA)
        XCTAssertEqual(simA.tickCount, 30)
        XCTAssertNil(simA.outcome)
    }

    func testOneFullRoundReachesSummaryStub() throws {
        let flow = PlayNowFlow(matchSeed: "BB-424242")
        try flow.runHarnessThroughDeploy(bluePick: 0)
        XCTAssertEqual(flow.phase, .combat)

        flow.runCombatToCompletionForHarness()
        XCTAssertEqual(flow.phase, .roundResult)
        XCTAssertNotNil(flow.match?.lastOutcome)
        XCTAssertEqual((flow.match?.blueWins ?? 0) + (flow.match?.redWins ?? 0), 1)

        flow.continueFromRoundResult()
        XCTAssertEqual(flow.phase, .escalation)
        XCTAssertEqual(flow.match?.phase, .escalationDraft)
        XCTAssertEqual(flow.match?.blueOffers.count, 3)

        flow.finishToSummaryStub()
        XCTAssertEqual(flow.phase, .matchSummary)
        XCTAssertTrue(flow.summaryIsStub)
        XCTAssertNotNil(flow.match?.rewards)
        XCTAssertEqual(flow.match?.roundHistory.count, 1)
    }

    private func combatFingerprint(_ sim: CombatSimState) -> String {
        sim.units.map { unit in
            String(format: "%@:%d:%.3f:%.3f:%.1f", unit.id, unit.alive ? 1 : 0, unit.x, unit.y, unit.hp)
        }.joined(separator: "|")
    }
}
