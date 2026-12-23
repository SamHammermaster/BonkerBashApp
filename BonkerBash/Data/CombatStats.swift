import Foundation

nonisolated enum SquadTier: Int, Codable, Hashable, Sendable, Comparable {
    case one = 1
    case two = 2
    case three = 3

    static func < (lhs: SquadTier, rhs: SquadTier) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    var next: SquadTier? {
        switch self {
        case .one: return .two
        case .two: return .three
        case .three: return nil
        }
    }
}

nonisolated enum CombatProjectileKind: String, Codable, Hashable, Sendable {
    case none, spine, glob
}

nonisolated struct BonkerCombatStats: Equatable, Sendable {
    let id: BonkerId
    let baseHp: Double
    let attackDamage: Double
    let attackCooldownSec: Double
    let attackRangeTiles: Double
    let moveSpeedTilesPerSec: Double
    let collisionRadius: Double
    let knockbackForce: Double
    let splashRadius: Double
    let projectileKind: CombatProjectileKind
    let projectileSpeed: Double
    let lobsOverWalls: Bool
    let smallReinforceDelta: Int
    let reinforceDelta: Int
    let maxChaosUnits: Int
}

nonisolated struct TierScalingProfile: Equatable, Sendable {
    let tier: SquadTier
    let label: String
    let stars: String
    let hpMult: Double
    let dmgMult: Double
    let visualScale: Double
    let accentHex: String
}

nonisolated enum DamageStyle: String, Sendable {
    case melee = "Melee"
    case ranged = "Ranged"
    case aoe = "AOE"
}

nonisolated struct ScaledBonkerCombatStats: Equatable, Sendable {
    let base: BonkerCombatStats
    let tierProfile: TierScalingProfile
    let maxHp: Double
    let attackDamage: Double
    let visualScale: Double
}

nonisolated enum CombatStatsCatalog {
    static let tierScaling: [SquadTier: TierScalingProfile] = [
        .one: TierScalingProfile(tier: .one, label: "Tier 1", stars: "★", hpMult: 1.0, dmgMult: 1.0, visualScale: 1.0, accentHex: "#d9c5a0"),
        .two: TierScalingProfile(tier: .two, label: "Veteran", stars: "★★", hpMult: 1.35, dmgMult: 1.3, visualScale: 1.14, accentHex: "#7fd4ff"),
        .three: TierScalingProfile(tier: .three, label: "Champion", stars: "★★★", hpMult: 1.8, dmgMult: 1.7, visualScale: 1.28, accentHex: "#ffd84d"),
    ]

    static let byId: [BonkerId: BonkerCombatStats] = [
        .grumple: BonkerCombatStats(id: .grumple, baseHp: 138, attackDamage: 15, attackCooldownSec: 1.22, attackRangeTiles: 0.92, moveSpeedTilesPerSec: 1.18, collisionRadius: 0.34, knockbackForce: 0.16, splashRadius: 0, projectileKind: .none, projectileSpeed: 0, lobsOverWalls: false, smallReinforceDelta: 2, reinforceDelta: 3, maxChaosUnits: 12),
        .plonker: BonkerCombatStats(id: .plonker, baseHp: 520, attackDamage: 24, attackCooldownSec: 1.48, attackRangeTiles: 1.05, moveSpeedTilesPerSec: 0.78, collisionRadius: 0.44, knockbackForce: 0.62, splashRadius: 0, projectileKind: .none, projectileSpeed: 0, lobsOverWalls: false, smallReinforceDelta: 1, reinforceDelta: 1, maxChaosUnits: 6),
        .pricklet: BonkerCombatStats(id: .pricklet, baseHp: 92, attackDamage: 16, attackCooldownSec: 1.18, attackRangeTiles: 5.2, moveSpeedTilesPerSec: 0.96, collisionRadius: 0.3, knockbackForce: 0.05, splashRadius: 0, projectileKind: .spine, projectileSpeed: 8.2, lobsOverWalls: false, smallReinforceDelta: 2, reinforceDelta: 3, maxChaosUnits: 12),
        .splort: BonkerCombatStats(id: .splort, baseHp: 380, attackDamage: 22, attackCooldownSec: 1.64, attackRangeTiles: 1.15, moveSpeedTilesPerSec: 0.94, collisionRadius: 0.42, knockbackForce: 0.16, splashRadius: 1.65, projectileKind: .none, projectileSpeed: 0, lobsOverWalls: false, smallReinforceDelta: 1, reinforceDelta: 1, maxChaosUnits: 6),
        .bonklet: BonkerCombatStats(id: .bonklet, baseHp: 68, attackDamage: 7, attackCooldownSec: 1.02, attackRangeTiles: 0.78, moveSpeedTilesPerSec: 1.62, collisionRadius: 0.27, knockbackForce: 0.08, splashRadius: 0, projectileKind: .none, projectileSpeed: 0, lobsOverWalls: false, smallReinforceDelta: 3, reinforceDelta: 5, maxChaosUnits: 16),
    ]

    static func stats(for id: BonkerId) -> BonkerCombatStats { byId[id]! }

    static func damageStyle(for bonkerId: BonkerId) -> DamageStyle {
        let stats = stats(for: bonkerId)
        if stats.projectileKind == .spine { return .ranged }
        if stats.projectileKind == .glob || stats.splashRadius >= 1.4 { return .aoe }
        return .melee
    }

    static func scaled(bonkerId: BonkerId, tier: SquadTier, bonusHpMult: Double = 1) -> ScaledBonkerCombatStats {
        let base = stats(for: bonkerId)
        let profile = tierScaling[tier]!
        let maxHp = (base.baseHp * profile.hpMult * bonusHpMult).rounded()
        let attackDamage = (base.attackDamage * profile.dmgMult * 100).rounded() / 100
        return ScaledBonkerCombatStats(
            base: base,
            tierProfile: profile,
            maxHp: maxHp,
            attackDamage: attackDamage,
            visualScale: profile.visualScale
        )
    }
}
