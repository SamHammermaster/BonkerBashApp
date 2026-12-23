import Foundation

nonisolated enum CombatSim {
    static let fixedDt = 1.0 / 30.0
    static let defaultRoundDurationSec = 48.0
    private static let wallPadding = 0.22
    private static let looseWaypointRadius = 0.65
    private static let koFadeDurationSec = 0.62

    static func create(_ options: CreateCombatSimOptions) -> CombatSimState {
        let isSuddenDeath = options.isSuddenDeath ?? (options.round >= 9)
        let maxDuration = options.maxDurationSec ?? defaultRoundDurationSec
        let state = CombatSimState(
            seed: options.seed,
            round: options.round,
            isSuddenDeath: isSuddenDeath,
            arena: options.arena,
            maxDurationSec: maxDuration,
            rngState: SeededRng.hashSeed("combat:\(options.seed):r\(options.round)")
        )

        var stackBuckets: [String: [MatchSquad]] = [:]
        for sq in options.squads {
            let key = "\(sq.side.rawValue):\(Pathfinding.coordKey(sq.deployZone.col, sq.deployZone.row))"
            stackBuckets[key, default: []].append(sq)
        }

        for sq in options.squads {
            let key = "\(sq.side.rawValue):\(Pathfinding.coordKey(sq.deployZone.col, sq.deployZone.row))"
            let bucket = stackBuckets[key] ?? [sq]
            let stackIndex = max(0, bucket.firstIndex(where: { $0.id == sq.id }) ?? 0)
            let stackTotal = bucket.count
            let scaled = CombatStatsCatalog.scaled(bonkerId: sq.bonkerId, tier: sq.tier, bonusHpMult: sq.bonusHpMult)

            state.squads.append(
                CombatSquadRuntime(squadId: sq.id, side: sq.side, bonkerId: sq.bonkerId, tier: sq.tier, order: sq.order, totalUnits: sq.unitCount)
            )

            let spawnOffsets = computeUnitSpawnOffsets(unitCount: sq.unitCount, stackIndex: stackIndex, stackTotal: stackTotal)
            let defaultFacing = BonkerAnimations.defaultFacing(for: sq.side == .blue ? .player : .opponent)

            for i in 0..<sq.unitCount {
                let pos = getSafeSpawnPoint(arena: options.arena, zone: sq.deployZone, offset: spawnOffsets[i])
                let startWaypointIdx = sq.routedPath.count > 1 ? 1 : 0
                let firstTarget = startWaypointIdx < sq.routedPath.count ? sq.routedPath[startWaypointIdx] : nil
                let initFacing = firstTarget.map { BonkerAnimations.facing(fromDeltaX: $0.col - pos.col, fallback: defaultFacing) } ?? defaultFacing
                state.units.append(
                    CombatUnit(
                        id: "\(sq.id)-u\(i + 1)",
                        squadId: sq.id,
                        side: sq.side,
                        bonkerId: sq.bonkerId,
                        tier: sq.tier,
                        order: sq.order,
                        routedPath: sq.routedPath,
                        visualScale: scaled.visualScale,
                        radius: scaled.base.collisionRadius,
                        x: pos.col,
                        y: pos.row,
                        facing: initFacing,
                        hp: scaled.maxHp,
                        maxHp: scaled.maxHp,
                        attackCooldown: 0.08 + nextRng(state) * 0.16,
                        nextWaypointIndex: startWaypointIdx,
                        pathCompleted: sq.routedPath.count <= 1,
                        cachedNavAge: nextRng(state) * 0.55
                    )
                )
            }
        }
        return state
    }

    @discardableResult
    static func step(_ state: CombatSimState, dt: Double = fixedDt) -> CombatSimState {
        state.recentAudioCues = []
        if state.outcome != nil { return state }

        state.elapsedSec += dt
        state.tickCount += 1

        let overtimeThreshold = state.isSuddenDeath ? state.maxDurationSec - 12 : state.maxDurationSec - 6
        if state.elapsedSec >= overtimeThreshold {
            state.overtimeActive = true
            let progress = clamp((state.elapsedSec - overtimeThreshold) / 6, 0, 1.5)
            state.damageRampMult = 1 + progress * (state.isSuddenDeath ? 0.85 : 0.65)
        }

        var unitById: [String: CombatUnit] = [:]
        var livingAll: [CombatUnit] = []
        var livingBlue: [CombatUnit] = []
        var livingRed: [CombatUnit] = []
        for u in state.units {
            u.prevX = u.x
            u.prevY = u.y
            unitById[u.id] = u
            if u.alive {
                livingAll.append(u)
                if u.side == .blue { livingBlue.append(u) } else { livingRed.append(u) }
            }
        }

        state.vfx = state.vfx.filter { v in
            v.age += dt
            return v.age < v.duration
        }

        updateProjectiles(state: state, dt: dt, unitById: unitById, livingBlue: livingBlue, livingRed: livingRed)

        var tickNavCache: [String: [ArenaPoint]] = [:]

        for unit in state.units {
            if !unit.alive {
                if unit.koTimer > 0 { unit.koTimer = max(0, unit.koTimer - dt) }
                continue
            }

            unit.animLockTimer = max(0, unit.animLockTimer - dt)
            unit.hitFlashTimer = max(0, unit.hitFlashTimer - dt)
            unit.attackCooldown = max(0, unit.attackCooldown - dt)
            unit.cachedNavAge += dt

            let allies = unit.side == .blue ? livingBlue : livingRed
            let enemies = unit.side == .blue ? livingRed : livingBlue
            if enemies.isEmpty {
                unit.animState = .idle
                continue
            }

            let scaled = CombatStatsCatalog.scaled(bonkerId: unit.bonkerId, tier: unit.tier)
            let base = scaled.base

            if unit.burstRemaining > 0 {
                unit.burstShotTimer -= dt
                if unit.burstShotTimer <= 0 {
                    let burstTarget = pickBestTarget(state: state, unit: unit, enemies: enemies, allies: allies, requireInEngageRadius: true)
                        ?? pickBestTarget(state: state, unit: unit, enemies: enemies, allies: allies, requireInEngageRadius: false)
                    if let burstTarget, distXY(unit.x, unit.y, burstTarget.x, burstTarget.y) <= base.attackRangeTiles + 0.6 {
                        unit.burstRemaining -= 1
                        unit.burstShotTimer = 0.14
                        unit.facing = BonkerAnimations.facing(fromDeltaX: burstTarget.x - unit.x, fallback: unit.facing)
                        unit.animState = .attack
                        unit.animLockTimer = 0.22
                        fireProjectile(state: state, attacker: unit, target: burstTarget, targetX: burstTarget.x, targetY: burstTarget.y, damage: scaled.attackDamage * 0.56, splashRadius: base.splashRadius, knockback: base.knockbackForce, speedMult: 1.08)
                        pushAudioCue(state, base.projectileKind == .spine ? .spineFire : .globSplat)
                    } else {
                        unit.burstRemaining = 0
                    }
                }
            }

            var target = pickBestTarget(state: state, unit: unit, enemies: enemies, allies: allies, requireInEngageRadius: true)
            if let current = target {
                unit.engagedTargetId = current.id
                unit.holdIdleTimer = 0
                let distToTarget = distXY(unit.x, unit.y, current.x, current.y)
                let effectiveRange = base.attackRangeTiles + current.radius
                let clearLos = hasAttackLineOfSight(arena: state.arena, attacker: unit, target: current)

                if distToTarget <= effectiveRange && clearLos {
                    unit.vx = 0
                    unit.vy = 0
                    unit.facing = BonkerAnimations.facing(fromDeltaX: current.x - unit.x, fallback: unit.facing)
                    if unit.attackCooldown <= 0 {
                        performBasicAttack(state: state, unit: unit, target: current, enemies: enemies)
                    } else if unit.animLockTimer <= 0 {
                        unit.animState = .idle
                    }
                    continue
                }

                if unit.order == .hold && !unit.pathCompleted && distToTarget > effectiveRange {
                    // Fall through to path following
                } else {
                    steerUnitToward(state: state, unit: unit, targetX: current.x, targetY: current.y, speedMult: 1, dt: dt, livingAll: livingAll, tickNavCache: &tickNavCache)
                    continue
                }
            } else {
                unit.engagedTargetId = nil
            }

            if !unit.pathCompleted && unit.nextWaypointIndex < unit.routedPath.count {
                let wp = unit.routedPath[unit.nextWaypointIndex]
                let distToWp = distXY(unit.x, unit.y, wp.col, wp.row)
                if distToWp <= looseWaypointRadius {
                    unit.nextWaypointIndex += 1
                    if unit.nextWaypointIndex >= unit.routedPath.count {
                        unit.pathCompleted = true
                    }
                } else {
                    steerUnitToward(state: state, unit: unit, targetX: wp.col, targetY: wp.row, speedMult: 1, dt: dt, livingAll: livingAll, tickNavCache: &tickNavCache)
                    continue
                }
            }

            if unit.order == .hold {
                unit.holdIdleTimer += dt
                if unit.holdIdleTimer < 2.2 {
                    unit.vx = 0
                    unit.vy = 0
                    if unit.animLockTimer <= 0 { unit.animState = .idle }
                    continue
                }
            }

            target = pickBestTarget(state: state, unit: unit, enemies: enemies, allies: allies, requireInEngageRadius: false)
            if let hunt = target {
                unit.engagedTargetId = hunt.id
                let distToTarget = distXY(unit.x, unit.y, hunt.x, hunt.y)
                let effectiveRange = base.attackRangeTiles + hunt.radius
                let clearLos = hasAttackLineOfSight(arena: state.arena, attacker: unit, target: hunt)
                if distToTarget <= effectiveRange && clearLos {
                    unit.vx = 0
                    unit.vy = 0
                    unit.facing = BonkerAnimations.facing(fromDeltaX: hunt.x - unit.x, fallback: unit.facing)
                    if unit.attackCooldown <= 0 {
                        performBasicAttack(state: state, unit: unit, target: hunt, enemies: enemies)
                    } else if unit.animLockTimer <= 0 {
                        unit.animState = .idle
                    }
                } else {
                    steerUnitToward(state: state, unit: unit, targetX: hunt.x, targetY: hunt.y, speedMult: 1, dt: dt, livingAll: livingAll, tickNavCache: &tickNavCache)
                }
            }
        }

        resolveCombatCrowding(arena: state.arena, livingAll: livingAll, dt: dt)

        let postBlueAlive = state.units.contains { $0.side == .blue && $0.alive }
        let postRedAlive = state.units.contains { $0.side == .red && $0.alive }
        if !postBlueAlive || !postRedAlive {
            state.outcome = buildRoundOutcome(state: state, reason: "elimination")
        } else if state.elapsedSec >= state.maxDurationSec {
            state.outcome = buildRoundOutcome(state: state, reason: "timer")
        }
        return state
    }

    static func runToCompletion(_ options: CreateCombatSimOptions, dt: Double = fixedDt) -> CombatSimState {
        let sim = create(options)
        let maxSteps = Int(ceil((sim.maxDurationSec + 2) / dt))
        var i = 0
        while i < maxSteps && sim.outcome == nil {
            step(sim, dt: dt)
            i += 1
        }
        return sim
    }

    // MARK: - Internals

    private static func nextRng(_ state: CombatSimState) -> Double {
        state.rngState = state.rngState &+ 0x6d2b_79f5
        var t = state.rngState
        t = (t ^ (t >> 15)) &* (t | 1)
        t ^= t &+ ((t ^ (t >> 7)) &* (t | 61))
        return Double(t ^ (t >> 14)) / 4_294_967_296.0
    }

    private static func nextId(_ state: CombatSimState, prefix: String) -> String {
        state.nextEntitySeq += 1
        return "\(prefix)-\(state.nextEntitySeq)"
    }

    private static func clamp(_ v: Double, _ minV: Double, _ maxV: Double) -> Double {
        max(minV, min(maxV, v))
    }

    private static func distXY(_ ax: Double, _ ay: Double, _ bx: Double, _ by: Double) -> Double {
        hypot(bx - ax, by - ay)
    }

    private static func isWalkableWithPadding(_ arena: StitchedArena, x: Double, y: Double) -> Bool {
        if x < wallPadding || x > Double(arena.width) - wallPadding || y < wallPadding || y > Double(arena.height) - wallPadding {
            return false
        }
        let checks: [(Double, Double)] = [
            (x, y),
            (x - wallPadding, y - wallPadding),
            (x + wallPadding, y - wallPadding),
            (x - wallPadding, y + wallPadding),
            (x + wallPadding, y + wallPadding),
        ]
        for (cx, cy) in checks {
            let c = Int(floor(cx))
            let r = Int(floor(cy))
            if c < 0 || c >= arena.width || r < 0 || r >= arena.height { return false }
            if !arena.cells[r][c].walkable { return false }
        }
        return true
    }

    private static func computeUnitSpawnOffsets(unitCount: Int, stackIndex: Int, stackTotal: Int) -> [ArenaPoint] {
        let stackAngle = stackTotal <= 1 ? 0.0 : (Double(stackIndex) / Double(stackTotal)) * .pi * 2 + .pi * 0.25
        let stackShift = stackTotal <= 1 ? 0.0 : min(0.32, 0.16 + Double(stackTotal) * 0.04)
        let baseDx = cos(stackAngle) * stackShift
        let baseDy = sin(stackAngle) * stackShift
        if unitCount <= 1 { return [ArenaPoint(col: baseDx, row: baseDy)] }

        var offsets: [ArenaPoint] = []
        for i in 0..<unitCount {
            let ring = i < 5 ? 0 : 1
            let ringCount = ring == 0 ? min(unitCount, 5) : unitCount - 5
            let idxInRing = ring == 0 ? i : i - 5
            let angle = (Double(idxInRing) / Double(max(1, ringCount))) * .pi * 2 + Double(ring) * 0.55
            let radius = ring == 0 ? (unitCount <= 3 ? 0.28 : 0.34) : 0.54
            offsets.append(ArenaPoint(col: baseDx + cos(angle) * radius, row: baseDy + sin(angle) * radius))
        }
        return offsets
    }

    private static func getSafeSpawnPoint(arena: StitchedArena, zone: GridCoord, offset: ArenaPoint) -> ArenaPoint {
        let raw = ArenaPoint(
            col: clamp(Double(zone.col) + 0.5 + offset.col, 0.3, Double(arena.width) - 0.3),
            row: clamp(Double(zone.row) + 0.5 + offset.row, 0.3, Double(arena.height) - 0.3)
        )
        if isWalkableWithPadding(arena, x: raw.col, y: raw.row) { return raw }
        if PathSmoothing.isArenaPointWalkable(arena, raw) { return raw }
        return PathSmoothing.snapPointToWalkable(arena, raw: raw, hintFrom: PathSmoothing.tileCenter(zone)).point
    }

    private static func pushAudioCue(_ state: CombatSimState, _ cue: CombatAudioCue) {
        if state.recentAudioCues.count < 8 && !state.recentAudioCues.contains(cue) {
            state.recentAudioCues.append(cue)
        }
    }

    private static func pushVfx(_ state: CombatSimState, kind: CombatVfxKind, side: ArenaSide, x: Double, y: Double, radius: Double, colorHex: String, label: String? = nil, duration: Double) {
        if state.vfx.count > 56 { state.vfx.removeFirst() }
        state.vfx.append(CombatVfxEvent(id: nextId(state, prefix: "vfx"), kind: kind, side: side, x: x, y: y, radius: radius, colorHex: colorHex, label: label, duration: duration))
    }

    private static func findSquadRuntime(_ state: CombatSimState, squadId: String) -> CombatSquadRuntime? {
        state.squads.first { $0.squadId == squadId }
    }

    private static func applyKnockback(arena: StitchedArena, target: CombatUnit, fromX: Double, fromY: Double, force: Double) {
        if !target.alive || force <= 0.01 { return }
        let resist = target.bonkerId == .plonker ? 0.45 : 1.0
        let effective = force * resist
        if effective <= 0.01 { return }
        let dx = target.x - fromX
        let dy = target.y - fromY
        let len = hypot(dx, dy) == 0 ? 1 : hypot(dx, dy)
        let nx = target.x + (dx / len) * effective
        let ny = target.y + (dy / len) * effective
        if isWalkableWithPadding(arena, x: nx, y: target.y) { target.x = nx }
        if isWalkableWithPadding(arena, x: target.x, y: ny) { target.y = ny }
    }

    private static func applyDamage(
        state: CombatSimState,
        attacker: CombatUnit?,
        attackerSquadId: String,
        target: CombatUnit,
        rawDamage: Double,
        knockbackForce: Double,
        sourceX: Double,
        sourceY: Double,
        showPop: Bool = true
    ) {
        if !target.alive { return }
        let finalDamage = max(1, Int((rawDamage * state.damageRampMult).rounded()))
        target.hp = max(0, target.hp - Double(finalDamage))
        target.hitFlashTimer = 0.16
        if let attacker { attacker.damageDealt += Double(finalDamage) }
        findSquadRuntime(state, squadId: attackerSquadId)?.totalDamageDealt += Double(finalDamage)

        if knockbackForce > 0.01 {
            applyKnockback(arena: state.arena, target: target, fromX: sourceX, fromY: sourceY, force: knockbackForce)
        }

        if showPop && (finalDamage >= 12 || state.vfx.count < 24) {
            pushVfx(
                state,
                kind: .damagePop,
                side: target.side,
                x: target.x + (nextRng(state) - 0.5) * 0.28,
                y: target.y - 0.28,
                radius: 0.3,
                colorHex: "#fff6d6",
                label: "-\(finalDamage)",
                duration: 0.52
            )
        }

        if target.hp <= 0 {
            target.alive = false
            target.animState = .ko
            target.koTimer = koFadeDurationSec
            target.engagedTargetId = nil
            if let attacker { attacker.kills += 1 }
            if let targetSq = findSquadRuntime(state, squadId: target.squadId) {
                targetSq.aliveUnits = max(0, targetSq.aliveUnits - 1)
            }
            pushAudioCue(state, .koPop)
            pushVfx(state, kind: .koPoof, side: target.side, x: target.x, y: target.y, radius: 0.72, colorHex: "#ffffff", duration: 0.52)
        } else if target.animLockTimer <= 0.02 {
            target.animState = .hit
            target.animLockTimer = 0.16
        }
    }

    private static func getEngageRadius(_ unit: CombatUnit) -> Double {
        let stats = CombatStatsCatalog.scaled(bonkerId: unit.bonkerId, tier: unit.tier).base
        switch unit.order {
        case .aggressive: return 5.5
        case .neutral: return 3.2
        case .supportive: return 3.6
        case .steady, .burst: return stats.attackRangeTiles + 1.25
        case .hold: return stats.attackRangeTiles + 0.55
        }
    }

    private static func hasAttackLineOfSight(arena: StitchedArena, attacker: CombatUnit, target: CombatUnit) -> Bool {
        let stats = CombatStatsCatalog.scaled(bonkerId: attacker.bonkerId, tier: attacker.tier).base
        if stats.projectileKind == .none || stats.lobsOverWalls { return true }
        return PathSmoothing.isSegmentClearOfWalls(arena, ArenaPoint(col: attacker.x, row: attacker.y), ArenaPoint(col: target.x, row: target.y))
    }

    private static func pickBestTarget(state: CombatSimState, unit: CombatUnit, enemies: [CombatUnit], allies: [CombatUnit], requireInEngageRadius: Bool) -> CombatUnit? {
        if enemies.isEmpty { return nil }
        let stats = CombatStatsCatalog.scaled(bonkerId: unit.bonkerId, tier: unit.tier).base
        let engageRadius = getEngageRadius(unit)

        var protectedAlly: CombatUnit?
        if unit.order == .supportive {
            var bestAllyDist = Double.infinity
            for ally in allies where ally.id != unit.id && ally.alive {
                if BonkerRoster.definition(for: ally.bonkerId).orderCategory == .ranged {
                    let d = distXY(unit.x, unit.y, ally.x, ally.y)
                    if d < bestAllyDist {
                        bestAllyDist = d
                        protectedAlly = ally
                    }
                }
            }
        }

        var bestEnemy: CombatUnit?
        var bestScore = Double.infinity
        for enemy in enemies {
            let d = distXY(unit.x, unit.y, enemy.x, enemy.y)
            let allyThreatDist = protectedAlly.map { distXY($0.x, $0.y, enemy.x, enemy.y) } ?? .infinity
            if requireInEngageRadius {
                let withinSelf = d <= engageRadius
                let withinAllyProtect = protectedAlly != nil && allyThreatDist <= 3.8 && d <= 5.6
                if !withinSelf && !withinAllyProtect { continue }
            }
            var score = d
            if enemy.id == unit.engagedTargetId { score -= 0.65 }
            if stats.projectileKind == .spine {
                let clear = hasAttackLineOfSight(arena: state.arena, attacker: unit, target: enemy)
                if !clear {
                    score += requireInEngageRadius && unit.order == .hold ? 12 : 2.6
                }
            }
            if protectedAlly != nil && allyThreatDist <= 3.8 { score -= 1.8 }
            if score < bestScore {
                bestScore = score
                bestEnemy = enemy
            }
        }
        return bestEnemy
    }

    private static func getNavigationWaypointToward(arena: StitchedArena, unit: CombatUnit, goalX: Double, goalY: Double, tickNavCache: inout [String: [ArenaPoint]]) -> ArenaPoint {
        if PathSmoothing.isSegmentClearOfWalls(arena, ArenaPoint(col: unit.x, row: unit.y), ArenaPoint(col: goalX, row: goalY)) {
            unit.cachedNavGoalKey = nil
            unit.cachedNavPath = []
            return ArenaPoint(col: goalX, row: goalY)
        }
        let startTile = PathSmoothing.pointToTile(ArenaPoint(col: unit.x, row: unit.y), width: arena.width, height: arena.height)
        let goalTile = PathSmoothing.pointToTile(ArenaPoint(col: goalX, row: goalY), width: arena.width, height: arena.height)
        let goalKey = "\(startTile.col),\(startTile.row)->\(goalTile.col),\(goalTile.row)"

        if unit.cachedNavGoalKey != goalKey || unit.cachedNavAge > 0.65 || unit.cachedNavPath.isEmpty {
            if let cached = tickNavCache[goalKey] {
                unit.cachedNavPath = cached
            } else {
                let tilePath = Pathfinding.findShortestPath(arena.cells, start: startTile, goal: goalTile)
                let pts: [ArenaPoint]
                if let tilePath, tilePath.count > 1 {
                    pts = tilePath.dropFirst().map { PathSmoothing.tileCenter($0) }
                } else {
                    pts = [ArenaPoint(col: goalX, row: goalY)]
                }
                tickNavCache[goalKey] = pts
                unit.cachedNavPath = pts
            }
            unit.cachedNavGoalKey = goalKey
            unit.cachedNavAge = 0
        }

        while unit.cachedNavPath.count > 1 && distXY(unit.x, unit.y, unit.cachedNavPath[0].col, unit.cachedNavPath[0].row) < 0.42 {
            unit.cachedNavPath.removeFirst()
        }
        return unit.cachedNavPath.first ?? ArenaPoint(col: goalX, row: goalY)
    }

    private static func steerUnitToward(
        state: CombatSimState,
        unit: CombatUnit,
        targetX: Double,
        targetY: Double,
        speedMult: Double,
        dt: Double,
        livingAll: [CombatUnit],
        tickNavCache: inout [String: [ArenaPoint]]
    ) {
        let stats = CombatStatsCatalog.scaled(bonkerId: unit.bonkerId, tier: unit.tier).base
        let speed = stats.moveSpeedTilesPerSec * speedMult
        let navPt = getNavigationWaypointToward(arena: state.arena, unit: unit, goalX: targetX, goalY: targetY, tickNavCache: &tickNavCache)
        let dx = navPt.col - unit.x
        let dy = navPt.row - unit.y
        let d = hypot(dx, dy)
        let dirX = d > 0.001 ? dx / d : 0
        let dirY = d > 0.001 ? dy / d : 0

        var sepX = 0.0
        var sepY = 0.0
        for other in livingAll where other.id != unit.id && other.alive {
            let ox = unit.x - other.x
            let oy = unit.y - other.y
            let minSep = (unit.radius + other.radius) * 1.16 + 0.08
            let distSq = ox * ox + oy * oy
            if distSq > 0.000001 && distSq < minSep * minSep {
                let od = sqrt(distSq)
                let push = (minSep - od) / minSep
                sepX += (ox / od) * push * 1.25
                sepY += (oy / od) * push * 1.25
            }
        }

        var moveX = dirX + sepX * 0.82
        var moveY = dirY + sepY * 0.82
        let mag = hypot(moveX, moveY)
        if mag > 0.001 {
            moveX /= mag
            moveY /= mag
        }

        let nextX = unit.x + moveX * speed * dt
        let nextY = unit.y + moveY * speed * dt
        if isWalkableWithPadding(state.arena, x: nextX, y: unit.y) {
            unit.x = nextX
        } else if PathSmoothing.isArenaPointWalkable(state.arena, ArenaPoint(col: nextX, row: unit.y)) {
            unit.x = nextX
        }
        if isWalkableWithPadding(state.arena, x: unit.x, y: nextY) {
            unit.y = nextY
        } else if PathSmoothing.isArenaPointWalkable(state.arena, ArenaPoint(col: unit.x, row: nextY)) {
            unit.y = nextY
        }

        unit.vx = moveX * speed
        unit.vy = moveY * speed
        unit.facing = BonkerAnimations.facing(fromDeltaX: moveX, fallback: unit.facing, threshold: 0.04)
        if unit.animLockTimer <= 0 { unit.animState = .walk }
    }

    private static func resolveCombatCrowding(arena: StitchedArena, livingAll: [CombatUnit], dt: Double) {
        let n = livingAll.count
        if n < 2 { return }
        let pushScale = min(1, dt * 3.8)
        for i in 0..<n {
            let a = livingAll[i]
            if !a.alive { continue }
            for j in (i + 1)..<n {
                let b = livingAll[j]
                if !b.alive { continue }
                let dx = b.x - a.x
                let dy = b.y - a.y
                let minSep = (a.radius + b.radius) * 1.12
                let distSq = dx * dx + dy * dy
                if distSq >= minSep * minSep { continue }

                let nx: Double
                let ny: Double
                let overlap: Double
                if distSq < 0.00001 {
                    let ang = Double((i * 7 + j * 13) % 12) * (.pi / 6)
                    nx = cos(ang)
                    ny = sin(ang)
                    overlap = minSep * 0.45
                } else {
                    let d = sqrt(distSq)
                    nx = dx / d
                    ny = dy / d
                    overlap = minSep - d
                }
                let delta = overlap * 0.42 * pushScale
                let ax = a.x - nx * delta
                let ay = a.y - ny * delta
                if isWalkableWithPadding(arena, x: ax, y: a.y) { a.x = ax }
                if isWalkableWithPadding(arena, x: a.x, y: ay) { a.y = ay }
                let bx = b.x + nx * delta
                let by = b.y + ny * delta
                if isWalkableWithPadding(arena, x: bx, y: b.y) { b.x = bx }
                if isWalkableWithPadding(arena, x: b.x, y: by) { b.y = by }
            }
        }
    }

    private static func fireProjectile(
        state: CombatSimState,
        attacker: CombatUnit,
        target: CombatUnit?,
        targetX: Double,
        targetY: Double,
        damage: Double,
        splashRadius: Double,
        knockback: Double,
        speedMult: Double = 1
    ) {
        let stats = CombatStatsCatalog.scaled(bonkerId: attacker.bonkerId, tier: attacker.tier).base
        if stats.projectileKind == .none { return }
        let profile = BonkerAnimations.profile(for: attacker.bonkerId)
        let dist = max(0.35, distXY(attacker.x, attacker.y, targetX, targetY))
        let duration = clamp(dist / (stats.projectileSpeed * speedMult), 0.14, 0.72)
        state.projectiles.append(
            CombatProjectile(
                id: nextId(state, prefix: "proj"),
                side: attacker.side,
                kind: stats.projectileKind,
                sourceUnitId: attacker.id,
                sourceSquadId: attacker.squadId,
                startX: attacker.x,
                startY: attacker.y,
                targetX: targetX,
                targetY: targetY,
                targetUnitId: target?.id,
                duration: duration,
                damage: damage,
                splashRadius: splashRadius,
                knockback: knockback,
                lobsOverWalls: stats.lobsOverWalls,
                colorHex: profile.vfxHex,
                accentHex: profile.vfxAccentHex
            )
        )
    }

    private static func performBasicAttack(state: CombatSimState, unit: CombatUnit, target: CombatUnit, enemies: [CombatUnit]) {
        let scaled = CombatStatsCatalog.scaled(bonkerId: unit.bonkerId, tier: unit.tier)
        let base = scaled.base
        let profile = BonkerAnimations.profile(for: unit.bonkerId)
        unit.facing = BonkerAnimations.facing(fromDeltaX: target.x - unit.x, fallback: unit.facing)
        unit.animState = .attack
        unit.animLockTimer = min(0.46, base.attackCooldownSec * 0.55)

        if base.projectileKind == .none {
            if unit.bonkerId == .splort {
                for e in enemies where e.alive {
                    let d = distXY(unit.x, unit.y, e.x, e.y)
                    let withinSpin = d <= base.splashRadius
                    let withinTargetMelee = e.id == target.id && d <= base.attackRangeTiles + e.radius
                    if withinSpin || withinTargetMelee {
                        applyDamage(state: state, attacker: unit, attackerSquadId: unit.squadId, target: e, rawDamage: scaled.attackDamage, knockbackForce: base.knockbackForce, sourceX: unit.x, sourceY: unit.y)
                    }
                }
                pushAudioCue(state, .globSplat)
                pushVfx(state, kind: .spinSlash, side: unit.side, x: unit.x, y: unit.y, radius: base.splashRadius, colorHex: profile.vfxHex, duration: 0.36)
                unit.attackCooldown = base.attackCooldownSec
                return
            }

            if base.splashRadius > 0 {
                for e in enemies where e.alive {
                    let d = distXY(target.x, target.y, e.x, e.y)
                    if d <= base.splashRadius {
                        let mult = e.id == target.id ? 1.0 : 0.65
                        applyDamage(state: state, attacker: unit, attackerSquadId: unit.squadId, target: e, rawDamage: scaled.attackDamage * mult, knockbackForce: base.knockbackForce, sourceX: unit.x, sourceY: unit.y)
                    }
                }
            } else {
                applyDamage(state: state, attacker: unit, attackerSquadId: unit.squadId, target: target, rawDamage: scaled.attackDamage, knockbackForce: base.knockbackForce, sourceX: unit.x, sourceY: unit.y)
            }

            pushAudioCue(state, unit.bonkerId == .plonker ? .shellShove : .meleeHit)
            pushVfx(state, kind: .hitBurst, side: unit.side, x: (unit.x + target.x) * 0.5, y: (unit.y + target.y) * 0.5, radius: unit.bonkerId == .plonker ? 0.56 : 0.5, colorHex: profile.vfxHex, duration: 0.28)
            unit.attackCooldown = base.attackCooldownSec
            return
        }

        if unit.order == .burst {
            if unit.burstRemaining <= 0 {
                unit.burstRemaining = 2
                unit.burstShotTimer = 0.14
                unit.attackCooldown = base.attackCooldownSec * 1.95
            }
            fireProjectile(state: state, attacker: unit, target: target, targetX: target.x, targetY: target.y, damage: scaled.attackDamage * 0.56, splashRadius: base.splashRadius, knockback: base.knockbackForce, speedMult: 1.08)
            pushAudioCue(state, base.projectileKind == .spine ? .spineFire : .globSplat)
            return
        }

        fireProjectile(state: state, attacker: unit, target: target, targetX: target.x, targetY: target.y, damage: scaled.attackDamage, splashRadius: base.splashRadius, knockback: base.knockbackForce)
        pushAudioCue(state, base.projectileKind == .spine ? .spineFire : .globSplat)
        unit.attackCooldown = base.attackCooldownSec
    }

    private static func updateProjectiles(state: CombatSimState, dt: Double, unitById: [String: CombatUnit], livingBlue: [CombatUnit], livingRed: [CombatUnit]) {
        var remaining: [CombatProjectile] = []
        for p in state.projectiles {
            p.prevProgress = p.progress
            p.progress += dt / p.duration
            let t = min(1, p.progress)
            let prevX = p.x
            let prevY = p.y
            p.x = p.startX + (p.targetX - p.startX) * t
            p.y = p.startY + (p.targetY - p.startY) * t

            if !p.lobsOverWalls && !PathSmoothing.isArenaPointWalkable(state.arena, ArenaPoint(col: p.x, row: p.y)) {
                pushVfx(state, kind: .hitBurst, side: p.side, x: prevX, y: prevY, radius: 0.32, colorHex: "#e6dcc8", duration: 0.2)
                continue
            }

            let enemies = p.side == .blue ? livingRed : livingBlue
            let attacker = unitById[p.sourceUnitId]

            if !p.lobsOverWalls && p.splashRadius <= 0.6 {
                var struck: CombatUnit?
                for e in enemies where e.alive {
                    let r = e.radius + 0.24
                    let dx = p.x - e.x
                    let dy = p.y - e.y
                    if dx * dx + dy * dy <= r * r {
                        struck = e
                        break
                    }
                }
                if let struck {
                    applyDamage(state: state, attacker: attacker, attackerSquadId: p.sourceSquadId, target: struck, rawDamage: p.damage, knockbackForce: p.knockback, sourceX: p.startX, sourceY: p.startY)
                    pushVfx(state, kind: .hitBurst, side: p.side, x: struck.x, y: struck.y, radius: 0.42, colorHex: p.colorHex, duration: 0.25)
                    continue
                }
            }

            if p.progress >= 1 {
                if p.splashRadius > 0.65 {
                    for e in enemies where e.alive {
                        let d = distXY(p.targetX, p.targetY, e.x, e.y)
                        if d <= p.splashRadius {
                            let falloff = d <= p.splashRadius * 0.55 ? 1.0 : 0.72
                            applyDamage(state: state, attacker: attacker, attackerSquadId: p.sourceSquadId, target: e, rawDamage: p.damage * falloff, knockbackForce: p.knockback, sourceX: p.targetX, sourceY: p.targetY)
                        }
                    }
                    pushVfx(state, kind: .splatRing, side: p.side, x: p.targetX, y: p.targetY, radius: p.splashRadius, colorHex: p.colorHex, duration: 0.42)
                    pushAudioCue(state, .globSplat)
                } else {
                    let directTarget =
                        enemies.first { $0.alive && $0.id == p.targetUnitId && distXY(p.targetX, p.targetY, $0.x, $0.y) <= 0.95 }
                        ?? enemies.first { $0.alive && distXY(p.targetX, p.targetY, $0.x, $0.y) <= 0.7 }
                    if let directTarget {
                        applyDamage(state: state, attacker: attacker, attackerSquadId: p.sourceSquadId, target: directTarget, rawDamage: p.damage, knockbackForce: p.knockback, sourceX: p.startX, sourceY: p.startY)
                        pushVfx(state, kind: .hitBurst, side: p.side, x: directTarget.x, y: directTarget.y, radius: 0.42, colorHex: p.colorHex, duration: 0.25)
                    }
                }
                continue
            }
            remaining.append(p)
        }
        state.projectiles = remaining
    }

    private static func buildRoundOutcome(state: CombatSimState, reason: String) -> CombatRoundOutcome {
        let blueUnits = state.units.filter { $0.side == .blue }
        let redUnits = state.units.filter { $0.side == .red }
        let blueAlive = blueUnits.filter(\.alive)
        let redAlive = redUnits.filter(\.alive)
        let blueMaxHp = max(1, blueUnits.reduce(0) { $0 + $1.maxHp })
        let redMaxHp = max(1, redUnits.reduce(0) { $0 + $1.maxHp })
        let blueHp = blueAlive.reduce(0) { $0 + $1.hp }
        let redHp = redAlive.reduce(0) { $0 + $1.hp }
        let blueHpPct = Int(((blueHp / blueMaxHp) * 100).rounded())
        let redHpPct = Int(((redHp / redMaxHp) * 100).rounded())

        let winner: ArenaSide
        if redAlive.isEmpty && !blueAlive.isEmpty {
            winner = .blue
        } else if blueAlive.isEmpty && !redAlive.isEmpty {
            winner = .red
        } else if blueHpPct != redHpPct {
            winner = blueHpPct > redHpPct ? .blue : .red
        } else if blueAlive.count != redAlive.count {
            winner = blueAlive.count > redAlive.count ? .blue : .red
        } else {
            let blueDmg = state.squads.filter { $0.side == .blue }.reduce(0.0) { $0 + $1.totalDamageDealt }
            let redDmg = state.squads.filter { $0.side == .red }.reduce(0.0) { $0 + $1.totalDamageDealt }
            winner = blueDmg >= redDmg ? .blue : .red
        }

        var mvp: CombatSquadRuntime?
        for sq in state.squads {
            if mvp == nil || sq.totalDamageDealt > mvp!.totalDamageDealt {
                mvp = sq
            }
        }

        return CombatRoundOutcome(
            winner: winner,
            reason: reason,
            durationSec: (state.elapsedSec * 10).rounded() / 10,
            blueSurvivors: blueAlive.count,
            redSurvivors: redAlive.count,
            blueTotalUnits: blueUnits.count,
            redTotalUnits: redUnits.count,
            blueHpPct: blueHpPct,
            redHpPct: redHpPct,
            mvpSquadId: mvp?.squadId,
            mvpBonkerId: mvp?.bonkerId,
            mvpSide: mvp?.side,
            mvpDamage: Int((mvp?.totalDamageDealt ?? 0).rounded())
        )
    }
}
