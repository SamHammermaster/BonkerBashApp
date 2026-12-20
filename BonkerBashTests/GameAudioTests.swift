import XCTest
@testable import BonkerBash

final class GameAudioTests: XCTestCase {
    func testMusicLoopsAreAudibleAndDistinct() {
        let menu = AudioSynth.musicLoop(.menu)
        let plan = AudioSynth.musicLoop(.plan)
        let battle = AudioSynth.musicLoop(.battle)
        XCTAssertGreaterThan(AudioSynth.peak(menu), 0.05)
        XCTAssertGreaterThan(AudioSynth.peak(plan), 0.05)
        XCTAssertGreaterThan(AudioSynth.peak(battle), 0.05)
        XCTAssertNotEqual(menu.count, battle.count)
        XCTAssertGreaterThan(AudioSynth.peak(AudioSynth.musicLoop(.victory)), 0.05)
        XCTAssertGreaterThan(AudioSynth.peak(AudioSynth.musicLoop(.defeat)), 0.05)
    }

    func testSfxCuesAreAudible() {
        let cues: [AudioSynth.Sfx] = [
            .pop, .confirm, .seamLock, .squadDrop, .enemyDeploy,
            .combat(.meleeHit), .combat(.shellShove), .combat(.spineFire),
            .combat(.globSplat), .combat(.koPop),
            .roundResult(won: true), .roundResult(won: false),
        ]
        for cue in cues {
            XCTAssertGreaterThan(AudioSynth.peak(AudioSynth.sfx(cue)), 0.02, "\(cue)")
        }
    }

    func testMatchMusicStagesFollowWebBeds() {
        XCTAssertEqual(MatchMusic.stage(phase: .deck, roundWinner: nil, matchWinner: nil), .plan)
        XCTAssertEqual(MatchMusic.stage(phase: .deploying, roundWinner: nil, matchWinner: nil), .plan)
        XCTAssertEqual(MatchMusic.stage(phase: .combat, roundWinner: nil, matchWinner: nil), .battle)
        XCTAssertEqual(MatchMusic.stage(phase: .roundResult, roundWinner: .blue, matchWinner: nil), .victory)
        XCTAssertEqual(MatchMusic.stage(phase: .roundResult, roundWinner: .red, matchWinner: nil), .defeat)
        XCTAssertEqual(MatchMusic.stage(phase: .matchSummary, roundWinner: .red, matchWinner: .blue), .victory)
    }

    @MainActor
    func testFullHarnessMatchReachesSummary() throws {
        let flow = PlayNowFlow(matchSeed: "BB-424242")
        try flow.runFullMatchForHarness()
        XCTAssertEqual(flow.phase, .matchSummary)
        XCTAssertEqual(flow.match?.phase, .matchEnd)
        XCTAssertNotNil(flow.match?.rewards)
        XCTAssertGreaterThanOrEqual((flow.match?.blueWins ?? 0) + (flow.match?.redWins ?? 0), 4)
    }
}
