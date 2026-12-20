import Combine
import Foundation

final class GuestProfileStore: ObservableObject {
    @Published private(set) var profile: PlayerProfile
    private let defaults: UserDefaults
    private var appliedMatchSeeds: Set<String>

    private static let appliedSeedsKey = "bonker-bash:applied-match-seeds:v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.profile = ProfileStore.load(from: defaults)
        if let stored = defaults.array(forKey: Self.appliedSeedsKey) as? [String] {
            self.appliedMatchSeeds = Set(stored)
        } else {
            self.appliedMatchSeeds = []
        }
        let soundOn = profile.settings.soundEnabled
        Task { @MainActor in
            GameAudio.shared.configure(soundEnabled: soundOn)
        }
    }

    func updateName(_ name: String) {
        profile.name = ProfileStore.sanitizeDisplayName(name, fallback: profile.name)
        persist()
    }

    func updateSquad(_ squad: SquadTuple) {
        profile.squad = ProfileStore.sanitizeSquad(squad.ids)
        persist()
    }

    func updateAvatar(_ choice: AvatarChoice) {
        profile.avatarChoice = choice
        persist()
    }

    func setSoundEnabled(_ enabled: Bool) {
        profile.settings.soundEnabled = enabled
        persist()
        Task { @MainActor in
            GameAudio.shared.setSoundEnabled(enabled)
        }
    }

    func setReducedMotion(_ enabled: Bool) {
        profile.settings.reducedMotion = enabled
        persist()
    }

    func resetGuestProfile() {
        profile = ProfileStore.createDefaultProfile()
        appliedMatchSeeds = []
        defaults.removeObject(forKey: Self.appliedSeedsKey)
        persist()
    }

    /// Applies engine `MatchRewards` once per `matchSeed`. Safe to call when a match summary appears.
    @discardableResult
    func applyMatchRewards(_ rewards: MatchRewards, matchSeed: String) -> Bool {
        guard !appliedMatchSeeds.contains(matchSeed) else { return false }
        profile = ProfileStore.applyMatchRewards(profile, rewards: rewards)
        appliedMatchSeeds.insert(matchSeed)
        persist()
        defaults.set(Array(appliedMatchSeeds), forKey: Self.appliedSeedsKey)
        return true
    }

    /// Stub hook for the current match host, which does not yet emit a summary.
    @discardableResult
    func applyMatchSummaryIfPresent(_ state: MatchState?) -> Bool {
        guard let state, state.phase == .matchEnd, let rewards = state.rewards else {
            return false
        }
        return applyMatchRewards(rewards, matchSeed: state.matchSeed)
    }

    private func persist() {
        ProfileStore.save(profile, to: defaults)
    }
}
