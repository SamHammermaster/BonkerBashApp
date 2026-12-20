import Foundation

nonisolated struct MatchSquad: Equatable, Sendable {
    var id: String
    var side: ArenaSide
    var squadIndex: Int
    var placedRound: Int
    var bonkerId: BonkerId
    var unitCount: Int
    var tier: SquadTier
    var deployZone: GridCoord
    var waypoints: [ArenaPoint]
    var routedPath: [ArenaPoint]
    var pathLengthTiles: Double
    var pathFollowPolicy: PathFollowPolicy
    var order: TroopOrderId
    var bonusHpMult: Double

    static func fromRound1(_ sq: DeployedSquad) -> MatchSquad {
        MatchSquad(
            id: sq.id,
            side: sq.side,
            squadIndex: sq.squadIndex,
            placedRound: 1,
            bonkerId: sq.bonkerId,
            unitCount: sq.unitCount,
            tier: sq.tier,
            deployZone: sq.deployZone,
            waypoints: sq.waypoints,
            routedPath: sq.routedPath,
            pathLengthTiles: sq.pathLengthTiles,
            pathFollowPolicy: sq.pathFollowPolicy,
            order: sq.order,
            bonusHpMult: 1
        )
    }
}

nonisolated enum CombatAudioCue: String, Sendable {
    case meleeHit = "melee-hit"
    case shellShove = "shell-shove"
    case spineFire = "spine-fire"
    case globSplat = "glob-splat"
    case koPop = "ko-pop"
}

nonisolated final class CombatUnit {
    let id: String
    let squadId: String
    let side: ArenaSide
    let bonkerId: BonkerId
    let tier: SquadTier
    let order: TroopOrderId
    let routedPath: [ArenaPoint]
    let visualScale: Double
    let radius: Double

    var prevX: Double
    var prevY: Double
    var x: Double
    var y: Double
    var vx: Double
    var vy: Double
    var facing: FacingDirection

    var hp: Double
    var maxHp: Double
    var alive: Bool

    var animState: BonkerAnimState
    var animLockTimer: Double
    var hitFlashTimer: Double
    var koTimer: Double

    var attackCooldown: Double
    var burstRemaining: Int
    var burstShotTimer: Double

    var nextWaypointIndex: Int
    var pathCompleted: Bool
    var engagedTargetId: String?
    var holdIdleTimer: Double

    var damageDealt: Double
    var kills: Int

    var cachedNavGoalKey: String?
    var cachedNavPath: [ArenaPoint]
    var cachedNavAge: Double

    init(
        id: String,
        squadId: String,
        side: ArenaSide,
        bonkerId: BonkerId,
        tier: SquadTier,
        order: TroopOrderId,
        routedPath: [ArenaPoint],
        visualScale: Double,
        radius: Double,
        x: Double,
        y: Double,
        facing: FacingDirection,
        hp: Double,
        maxHp: Double,
        attackCooldown: Double,
        nextWaypointIndex: Int,
        pathCompleted: Bool,
        cachedNavAge: Double
    ) {
        self.id = id
        self.squadId = squadId
        self.side = side
        self.bonkerId = bonkerId
        self.tier = tier
        self.order = order
        self.routedPath = routedPath
        self.visualScale = visualScale
        self.radius = radius
        self.prevX = x
        self.prevY = y
        self.x = x
        self.y = y
        self.vx = 0
        self.vy = 0
        self.facing = facing
        self.hp = hp
        self.maxHp = maxHp
        self.alive = true
        self.animState = .idle
        self.animLockTimer = 0
        self.hitFlashTimer = 0
        self.koTimer = 0
        self.attackCooldown = attackCooldown
        self.burstRemaining = 0
        self.burstShotTimer = 0
        self.nextWaypointIndex = nextWaypointIndex
        self.pathCompleted = pathCompleted
        self.engagedTargetId = nil
        self.holdIdleTimer = 0
        self.damageDealt = 0
        self.kills = 0
        self.cachedNavGoalKey = nil
        self.cachedNavPath = []
        self.cachedNavAge = cachedNavAge
    }
}

nonisolated final class CombatSquadRuntime {
    let squadId: String
    let side: ArenaSide
    let bonkerId: BonkerId
    let tier: SquadTier
    let order: TroopOrderId
    let totalUnits: Int
    var aliveUnits: Int
    var totalDamageDealt: Double

    init(squadId: String, side: ArenaSide, bonkerId: BonkerId, tier: SquadTier, order: TroopOrderId, totalUnits: Int) {
        self.squadId = squadId
        self.side = side
        self.bonkerId = bonkerId
        self.tier = tier
        self.order = order
        self.totalUnits = totalUnits
        self.aliveUnits = totalUnits
        self.totalDamageDealt = 0
    }
}

nonisolated final class CombatProjectile {
    let id: String
    let side: ArenaSide
    let kind: CombatProjectileKind
    let sourceUnitId: String
    let sourceSquadId: String
    let startX: Double
    let startY: Double
    let targetX: Double
    let targetY: Double
    let targetUnitId: String?
    let duration: Double
    let damage: Double
    let splashRadius: Double
    let knockback: Double
    let lobsOverWalls: Bool
    let colorHex: String
    let accentHex: String
    var x: Double
    var y: Double
    var prevProgress: Double
    var progress: Double

    init(
        id: String,
        side: ArenaSide,
        kind: CombatProjectileKind,
        sourceUnitId: String,
        sourceSquadId: String,
        startX: Double,
        startY: Double,
        targetX: Double,
        targetY: Double,
        targetUnitId: String?,
        duration: Double,
        damage: Double,
        splashRadius: Double,
        knockback: Double,
        lobsOverWalls: Bool,
        colorHex: String,
        accentHex: String
    ) {
        self.id = id
        self.side = side
        self.kind = kind
        self.sourceUnitId = sourceUnitId
        self.sourceSquadId = sourceSquadId
        self.startX = startX
        self.startY = startY
        self.targetX = targetX
        self.targetY = targetY
        self.targetUnitId = targetUnitId
        self.duration = duration
        self.damage = damage
        self.splashRadius = splashRadius
        self.knockback = knockback
        self.lobsOverWalls = lobsOverWalls
        self.colorHex = colorHex
        self.accentHex = accentHex
        self.x = startX
        self.y = startY
        self.prevProgress = 0
        self.progress = 0
    }
}

nonisolated enum CombatVfxKind: String, Sendable {
    case hitBurst = "hit-burst"
    case splatRing = "splat-ring"
    case spinSlash = "spin-slash"
    case koPoof = "ko-poof"
    case damagePop = "damage-pop"
}

nonisolated final class CombatVfxEvent {
    let id: String
    let kind: CombatVfxKind
    let side: ArenaSide
    let x: Double
    let y: Double
    let radius: Double
    let colorHex: String
    let label: String?
    var age: Double
    let duration: Double

    init(id: String, kind: CombatVfxKind, side: ArenaSide, x: Double, y: Double, radius: Double, colorHex: String, label: String?, duration: Double) {
        self.id = id
        self.kind = kind
        self.side = side
        self.x = x
        self.y = y
        self.radius = radius
        self.colorHex = colorHex
        self.label = label
        self.age = 0
        self.duration = duration
    }
}

nonisolated struct CombatRoundOutcome: Equatable, Sendable {
    var winner: ArenaSide
    var reason: String
    var durationSec: Double
    var blueSurvivors: Int
    var redSurvivors: Int
    var blueTotalUnits: Int
    var redTotalUnits: Int
    var blueHpPct: Int
    var redHpPct: Int
    var mvpSquadId: String?
    var mvpBonkerId: BonkerId?
    var mvpSide: ArenaSide?
    var mvpDamage: Int
}

nonisolated final class CombatSimState {
    let seed: String
    let round: Int
    let isSuddenDeath: Bool
    let arena: StitchedArena
    let maxDurationSec: Double
    var elapsedSec: Double
    var tickCount: Int
    var rngState: UInt32
    var nextEntitySeq: Int
    var overtimeActive: Bool
    var damageRampMult: Double
    var units: [CombatUnit]
    var squads: [CombatSquadRuntime]
    var projectiles: [CombatProjectile]
    var vfx: [CombatVfxEvent]
    var recentAudioCues: [CombatAudioCue]
    var outcome: CombatRoundOutcome?

    init(seed: String, round: Int, isSuddenDeath: Bool, arena: StitchedArena, maxDurationSec: Double, rngState: UInt32) {
        self.seed = seed
        self.round = round
        self.isSuddenDeath = isSuddenDeath
        self.arena = arena
        self.maxDurationSec = maxDurationSec
        self.elapsedSec = 0
        self.tickCount = 0
        self.rngState = rngState
        self.nextEntitySeq = 0
        self.overtimeActive = false
        self.damageRampMult = 1
        self.units = []
        self.squads = []
        self.projectiles = []
        self.vfx = []
        self.recentAudioCues = []
        self.outcome = nil
    }
}

nonisolated struct CreateCombatSimOptions {
    var arena: StitchedArena
    var squads: [MatchSquad]
    var seed: String
    var round: Int
    var isSuddenDeath: Bool? = nil
    var maxDurationSec: Double? = nil
}
