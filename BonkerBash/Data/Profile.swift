import Foundation

nonisolated enum AvatarChoice: Equatable, Hashable, Sendable {
    case google
    case bonker(BonkerId)
}

nonisolated extension AvatarChoice: Codable {
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        if raw == "google" {
            self = .google
        } else if let id = BonkerId(rawValue: raw) {
            self = .bonker(id)
        } else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unknown avatar choice \(raw)"
            )
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .google:
            try container.encode("google")
        case .bonker(let id):
            try container.encode(id.rawValue)
        }
    }

    var portraitName: String {
        switch self {
        case .google:
            return BonkerRoster.definition(for: .grumple).name
        case .bonker(let id):
            return BonkerRoster.definition(for: id).name
        }
    }
}

nonisolated struct PlayerSettings: Equatable, Codable, Sendable {
    var soundEnabled: Bool
    var reducedMotion: Bool

    static let `default` = PlayerSettings(soundEnabled: true, reducedMotion: false)
}

nonisolated struct PlayerProfile: Equatable, Codable, Sendable {
    var name: String
    var level: Int
    var trophies: Int
    var sparks: Int
    var sparksCap: Int
    var wins: Int
    var losses: Int
    var matchesPlayed: Int
    var avatarChoice: AvatarChoice
    var squad: SquadTuple
    var settings: PlayerSettings
}

nonisolated enum ProfileStore {
    static let storageKey = "bonker-bash:profile:v1"
    static let maxDisplayNameLength = 18

    static func createDefaultProfile() -> PlayerProfile {
        PlayerProfile(
            name: "Guest",
            level: 1,
            trophies: 0,
            sparks: 0,
            sparksCap: 500,
            wins: 0,
            losses: 0,
            matchesPlayed: 0,
            avatarChoice: .bonker(.grumple),
            squad: BonkerRoster.defaultSquad,
            settings: .default
        )
    }

    static func sanitizeDisplayName(_ input: String?, fallback: String = "Guest") -> String {
        guard let input else { return fallback }
        let collapsed = input
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let clipped = String(collapsed.prefix(maxDisplayNameLength))
        return clipped.isEmpty ? fallback : clipped
    }

    static func sanitizeAvatarChoice(_ input: String?, fallback: AvatarChoice = .bonker(.grumple)) -> AvatarChoice {
        guard let input else { return fallback }
        if input == "google" { return .google }
        if let id = BonkerId(rawValue: input) { return .bonker(id) }
        return fallback
    }

    static func sanitizeSettings(_ input: PlayerSettings?, fallback: PlayerSettings = .default) -> PlayerSettings {
        input ?? fallback
    }

    static func sanitizeSquad(_ input: [String]?) -> SquadTuple {
        sanitizeSquad(input?.compactMap(BonkerId.init(rawValue:)))
    }

    static func sanitizeSquad(_ input: [BonkerId]?) -> SquadTuple {
        guard let input, input.count == 4 else {
            return BonkerRoster.defaultSquad
        }
        var seen = Set<BonkerId>()
        var valid: [BonkerId] = []
        for id in input where !seen.contains(id) {
            seen.insert(id)
            valid.append(id)
        }
        for fallback in BonkerRoster.defaultSquad.ids where valid.count < 4 {
            if !seen.contains(fallback) {
                seen.insert(fallback)
                valid.append(fallback)
            }
        }
        for id in BonkerId.allCases where valid.count < 4 {
            if !seen.contains(id) {
                seen.insert(id)
                valid.append(id)
            }
        }
        return SquadTuple(valid)
    }

    static func replaceSquadSlot(_ squad: SquadTuple, slotIndex: Int, nextBonker: BonkerId) -> SquadTuple {
        precondition((0..<4).contains(slotIndex), "Squad slot must be 0...3")
        var next = squad.ids
        if let existingIndex = next.firstIndex(of: nextBonker), existingIndex != slotIndex {
            next[existingIndex] = next[slotIndex]
        }
        next[slotIndex] = nextBonker
        return SquadTuple(next)
    }

    static func toggleSquadMember(_ selected: [BonkerId], bonkerId: BonkerId) -> [BonkerId] {
        if selected.contains(bonkerId) {
            return selected.filter { $0 != bonkerId }
        }
        if selected.count >= 4 {
            return selected
        }
        return selected + [bonkerId]
    }

    static func toSquadTuple(_ selected: [BonkerId]) -> SquadTuple? {
        guard selected.count == 4 else { return nil }
        var unique = Set<BonkerId>()
        for id in selected {
            if unique.contains(id) { return nil }
            unique.insert(id)
        }
        return SquadTuple(selected)
    }

    static func computeWinRate(wins: Int, matchesPlayed: Int) -> Int {
        guard matchesPlayed > 0 else { return 0 }
        return Int((Double(max(0, wins)) / Double(matchesPlayed) * 100).rounded())
    }

    static func sanitize(_ profile: PlayerProfile) -> PlayerProfile {
        let defaults = createDefaultProfile()
        return PlayerProfile(
            name: sanitizeDisplayName(profile.name, fallback: defaults.name),
            level: profile.level >= 1 ? profile.level : defaults.level,
            trophies: max(0, profile.trophies),
            sparks: max(0, profile.sparks),
            sparksCap: profile.sparksCap > 0 ? profile.sparksCap : defaults.sparksCap,
            wins: max(0, profile.wins),
            losses: max(0, profile.losses),
            matchesPlayed: max(0, profile.matchesPlayed),
            avatarChoice: {
                if case .bonker = profile.avatarChoice { return profile.avatarChoice }
                if case .google = profile.avatarChoice { return profile.avatarChoice }
                return defaults.avatarChoice
            }(),
            squad: sanitizeSquad(profile.squad.ids),
            settings: profile.settings
        )
    }

    static func load(from defaults: UserDefaults) -> PlayerProfile {
        let fallback = createDefaultProfile()
        guard let data = defaults.data(forKey: storageKey) else { return fallback }
        do {
            let decoded = try JSONDecoder().decode(PlayerProfile.self, from: data)
            return sanitize(decoded)
        } catch {
            return fallback
        }
    }

    static func save(_ profile: PlayerProfile, to defaults: UserDefaults) {
        let sanitized = sanitize(profile)
        guard let data = try? JSONEncoder().encode(sanitized) else { return }
        defaults.set(data, forKey: storageKey)
    }

    static func applyMatchRewards(_ profile: PlayerProfile, rewards: MatchRewards) -> PlayerProfile {
        var next = sanitize(profile)
        next.trophies = max(0, next.trophies + rewards.trophyDelta)
        next.sparks = min(next.sparksCap, next.sparks + max(0, rewards.sparksEarned))
        let won = rewards.winner == .blue
        next.wins += won ? 1 : 0
        next.losses += won ? 0 : 1
        next.matchesPlayed += 1
        return next
    }
}
