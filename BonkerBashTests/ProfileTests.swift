import XCTest
@testable import BonkerBash

final class ProfileTests: XCTestCase {
    func testDefaultProfileMatchesWebGuestShape() {
        let profile = ProfileStore.createDefaultProfile()
        XCTAssertEqual(profile.name, "Guest")
        XCTAssertEqual(profile.level, 1)
        XCTAssertEqual(profile.trophies, 0)
        XCTAssertEqual(profile.sparks, 0)
        XCTAssertEqual(profile.sparksCap, 500)
        XCTAssertEqual(profile.squad.ids, BonkerRoster.defaultSquad.ids)
        XCTAssertTrue(profile.settings.soundEnabled)
        XCTAssertFalse(profile.settings.reducedMotion)
    }

    func testSanitizeSquadFillsInvalidAndDuplicateIds() {
        XCTAssertEqual(
            ProfileStore.sanitizeSquad(["grumple", "grumple", "unknown", "nope"]).ids,
            BonkerRoster.defaultSquad.ids
        )
        XCTAssertEqual(
            ProfileStore.replaceSquadSlot(BonkerRoster.defaultSquad, slotIndex: 3, nextBonker: .bonklet).ids,
            [.grumple, .plonker, .pricklet, .bonklet]
        )
        XCTAssertEqual(
            ProfileStore.replaceSquadSlot(
                SquadTuple([.grumple, .plonker, .pricklet, .bonklet]),
                slotIndex: 0,
                nextBonker: .plonker
            ).ids,
            [.plonker, .grumple, .pricklet, .bonklet]
        )
    }

    func testToggleSquadMemberCapsAtFour() {
        let start = BonkerRoster.defaultSquad.ids
        let withoutSplort = ProfileStore.toggleSquadMember(start, bonkerId: .splort)
        XCTAssertEqual(withoutSplort, [.grumple, .plonker, .pricklet])
        XCTAssertNil(ProfileStore.toSquadTuple(withoutSplort))

        let withBonklet = ProfileStore.toggleSquadMember(withoutSplort, bonkerId: .bonklet)
        XCTAssertEqual(withBonklet, [.grumple, .plonker, .pricklet, .bonklet])
        XCTAssertEqual(ProfileStore.toggleSquadMember(withBonklet, bonkerId: .splort), withBonklet)
    }

    func testUserDefaultsRoundTripAndRewardApply() {
        let suite = "bonker-bash.tests.profile.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            XCTFail("Expected suite defaults")
            return
        }
        defaults.removePersistentDomain(forName: suite)

        var profile = ProfileStore.load(from: defaults)
        XCTAssertEqual(profile.name, "Guest")

        profile.name = ProfileStore.sanitizeDisplayName("  Sam   The   BonkerKing  ")
        profile.squad = SquadTuple([.bonklet, .plonker, .pricklet, .splort])
        profile.settings.soundEnabled = false
        profile.settings.reducedMotion = true
        ProfileStore.save(profile, to: defaults)

        let reloaded = ProfileStore.load(from: defaults)
        XCTAssertEqual(reloaded.name, "Sam The BonkerKing")
        XCTAssertEqual(reloaded.squad.ids, [.bonklet, .plonker, .pricklet, .splort])
        XCTAssertFalse(reloaded.settings.soundEnabled)
        XCTAssertTrue(reloaded.settings.reducedMotion)

        let win = MatchFsm.computeRewards(winner: .blue, blueWins: 4, redWins: 2, roundsPlayed: 6, currentTrophies: 0)
        let afterWin = ProfileStore.applyMatchRewards(reloaded, rewards: win)
        XCTAssertEqual(afterWin.trophies, 30)
        XCTAssertEqual(afterWin.sparks, 45 + 4 * 10)
        XCTAssertEqual(afterWin.wins, 1)
        XCTAssertEqual(afterWin.matchesPlayed, 1)

        let loss = MatchFsm.computeRewards(winner: .red, blueWins: 1, redWins: 4, roundsPlayed: 5, currentTrophies: afterWin.trophies)
        let afterLoss = ProfileStore.applyMatchRewards(afterWin, rewards: loss)
        XCTAssertEqual(afterLoss.trophies, 24)
        XCTAssertEqual(afterLoss.losses, 1)

        defaults.removePersistentDomain(forName: suite)
    }

    func testRealmProgressMatchesWebEarthLadder() {
        XCTAssertEqual(RealmLadder.realm(for: 0).id, .earth)
        XCTAssertEqual(RealmLadder.realm(for: 1500).id, .badlands)
        let earth = RealmLadder.progress(for: 750)
        XCTAssertEqual(earth.current.id, .earth)
        XCTAssertEqual(earth.next?.id, .badlands)
        XCTAssertEqual(earth.progressPercent, 50)
        XCTAssertEqual(earth.trophiesRemaining, 750)
    }
}
