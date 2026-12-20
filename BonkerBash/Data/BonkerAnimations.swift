import Foundation

nonisolated enum TeamSide: String, Sendable {
    case player, opponent
}

/// Horizontal facing on the battlefield: +1 faces +X (right), -1 faces -X (left).
nonisolated enum FacingDirection: Int, Sendable {
    case left = -1
    case right = 1
}

nonisolated enum BonkerAnimState: String, Sendable {
    case idle, walk, attack, hit, ko
}

nonisolated struct BonkerAnimationProfile: Equatable, Sendable {
    let id: BonkerId
    let sizeScale: Double
    let groundOffsetPct: Double
    let vfxHex: String
    let vfxAccentHex: String
    let projectileKind: CombatProjectileKind
}

nonisolated enum BonkerAnimations {
    static let profiles: [BonkerId: BonkerAnimationProfile] = [
        .grumple: BonkerAnimationProfile(id: .grumple, sizeScale: 1.0, groundOffsetPct: 4.7, vfxHex: "#ff7a33", vfxAccentHex: "#ffd24a", projectileKind: .none),
        .plonker: BonkerAnimationProfile(id: .plonker, sizeScale: 1.02, groundOffsetPct: 3.8, vfxHex: "#6ce5a8", vfxAccentHex: "#a8e070", projectileKind: .none),
        .pricklet: BonkerAnimationProfile(id: .pricklet, sizeScale: 0.98, groundOffsetPct: 5.3, vfxHex: "#f5cf68", vfxAccentHex: "#f0486c", projectileKind: .spine),
        .splort: BonkerAnimationProfile(id: .splort, sizeScale: 1.08, groundOffsetPct: 6.8, vfxHex: "#63e85c", vfxAccentHex: "#c6ff66", projectileKind: .none),
        .bonklet: BonkerAnimationProfile(id: .bonklet, sizeScale: 1.04, groundOffsetPct: 7.3, vfxHex: "#f06292", vfxAccentHex: "#ffd5e5", projectileKind: .none),
    ]

    static func profile(for id: BonkerId) -> BonkerAnimationProfile { profiles[id]! }

    static func defaultFacing(for team: TeamSide) -> FacingDirection {
        team == .player ? .right : .left
    }

    static func facing(fromDeltaX dx: Double, fallback: FacingDirection = .right, threshold: Double = 0.002) -> FacingDirection {
        if abs(dx) <= threshold { return fallback }
        return dx >= 0 ? .right : .left
    }
}
