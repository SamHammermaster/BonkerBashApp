import SwiftUI

/// SwiftUI host for the web-parity CartoonArena: Canvas map + full-size PNG units.
struct CartoonArenaView: View {
    @ObservedObject var flow: PlayNowFlow
    var reducedMotion: Bool = false

    var body: some View {
        GeometryReader { geo in
            let layout = ArenaLayout.fitting(
                sceneSize: geo.size,
                topInset: arenaTopInset,
                bottomInset: arenaBottomInset
            )
            ZStack {
                Canvas { context, size in
                    paintGround(context: context, size: size, layout: layout)
                }
                .accessibilityIdentifier("arenaCartoonView")

                unitLayer(layout: layout, behindWalls: true)

                Canvas { context, _ in
                    paintWalls(context: context, layout: layout)
                }
                .allowsHitTesting(false)

                unitLayer(layout: layout, behindWalls: false)

                tileHits(layout: layout)

                deployChrome
            }
            .contentShape(Rectangle())
            .gesture(pathDragGesture(layout: layout))
            .simultaneousGesture(
                SpatialTapGesture().onEnded { event in
                    handleTap(at: event.location, layout: layout)
                }
            )
        }
    }

    private func paintGround(context: GraphicsContext, size: CGSize, layout: ArenaLayout) {
        guard let snapshot = arenaSnapshot else { return }
        CartoonArenaPainter.draw(
            context: context,
            size: size,
            projection: layout.projection,
            arena: snapshot.arena,
            squads: snapshot.squads,
            openZones: snapshot.openZones,
            customBlue: snapshot.customBlue,
            customRed: snapshot.customRed,
            stampTiles: snapshot.stampTiles,
            hideUnits: snapshot.hideDeployUnits,
            occupancy: snapshot.occupancy
        )
    }

    private func paintWalls(context: GraphicsContext, layout: ArenaLayout) {
        guard let snapshot = arenaSnapshot else { return }
        CartoonArenaPainter.drawWallLayer(
            context: context,
            projection: layout.projection,
            arena: snapshot.arena,
            squads: snapshot.squads,
            fadeOccludingWalls: flow.phase != .combat && flow.phase != .roundResult && flow.phase != .matchSummary
        )
    }

    @ViewBuilder
    private func unitLayer(layout: ArenaLayout, behindWalls: Bool) -> some View {
        let _ = flow.combatRevision
        let _ = flow.escalationRevision
        if flow.phase == .combat || flow.phase == .roundResult || flow.phase == .matchSummary,
           let sim = flow.combatSim {
            let units = sim.units.filter { $0.alive || $0.koTimer > 0 }
                .sorted { interpolated($0).row < interpolated($1).row }
            ForEach(units, id: \.id) { unit in
                let pos = interpolated(unit)
                if isBehindWall(col: pos.col, row: pos.row, arena: sim.arena) == behindWalls {
                    combatUnit(unit, sim: sim, layout: layout)
                }
            }
        } else if let snapshot = arenaSnapshot, !snapshot.hideDeployUnits {
            ForEach(snapshot.squads, id: \.squad.id) { item in
                let row = Double(item.squad.deployZone.row) + 0.5
                let col = Double(item.squad.deployZone.col) + 0.5
                if isBehindWall(col: col, row: row, arena: snapshot.arena) == behindWalls {
                    deploySquad(item, layout: layout)
                }
            }
        }
    }

    private func combatUnit(_ unit: CombatUnit, sim: CombatSimState, layout: ArenaLayout) -> some View {
        let pos = interpolated(unit)
        let point = layout.projection.project(col: pos.col, row: pos.row, elev: 0.08)
        let depth = layout.projection.perspectiveScale(atRow: pos.row)
        let size = CartoonArenaUnits.combatSize(
            bonkerId: unit.bonkerId,
            visualScale: unit.visualScale,
            tileSize: layout.tileSize,
            depth: depth
        )
        return BonkerUnitSpriteView(
            bonkerId: unit.bonkerId,
            side: unit.side,
            facing: unit.facing,
            state: unit.animState,
            size: size,
            showHpBar: unit.alive && (unit.hp < unit.maxHp || unit.bonkerId == .plonker || unit.bonkerId == .splort),
            hp: unit.hp,
            maxHp: unit.maxHp,
            hitFlash: unit.hitFlashTimer > 0,
            reducedMotion: reducedMotion,
            animateIdle: flow.phase == .combat && !flow.paused
        )
        .position(x: point.x, y: point.y - size * 0.42)
        .zIndex(pos.row)
        .allowsHitTesting(false)
    }

    private func deploySquad(_ item: CartoonArenaPainter.SquadDraw, layout: ArenaLayout) -> some View {
        let squad = item.squad
        let formation = CartoonArenaPainter.formation(unitCount: squad.unitCount)
        let visual = CombatStatsCatalog.tierScaling[squad.tier]?.visualScale ?? 1
        let next = squad.waypoints.dropFirst().first
        let dx = (next?.col ?? (squad.side == .blue ? 1 : -1)) - (Double(squad.deployZone.col) + 0.5)
        let facing: FacingDirection = dx >= -0.05 ? .right : .left
        return ZStack {
            ForEach(Array(formation.enumerated()), id: \.offset) { _, unit in
                let col = Double(squad.deployZone.col) + 0.5 + unit.dc
                let row = Double(squad.deployZone.row) + 0.5 + unit.dr
                let point = layout.projection.project(col: col, row: row, elev: 0.08)
                let depth = layout.projection.perspectiveScale(atRow: row)
                let size = CartoonArenaUnits.deploySize(
                    formationSize: unit.size,
                    tileSize: layout.tileSize,
                    depth: depth,
                    visualScale: visual
                )
                BonkerUnitSpriteView(
                    bonkerId: squad.bonkerId,
                    side: squad.side,
                    facing: facing,
                    size: size,
                    showGroundRing: true,
                    reducedMotion: reducedMotion,
                    animateIdle: false
                )
                .position(x: point.x, y: point.y - size * 0.42)
            }
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func tileHits(layout: ArenaLayout) -> some View {
        if let board = flow.board, flow.phase == .deploying, board.selectedBonkerId != nil {
            ForEach(board.availableBlueZones, id: \.self) { zone in
                let center = layout.tileCenter(zone)
                Button {
                    board.tapDeployZone(zone)
                } label: {
                    Color.clear
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .position(center)
                .accessibilityIdentifier("tile-\(zone.col)-\(zone.row)")
            }
        }
    }

    @ViewBuilder
    private var deployChrome: some View {
        if flow.phase == .deploying, let board = flow.board {
            VStack {
                Text(deployHint(board))
                    .font(.bbDisplay(13))
                    .foregroundStyle(Color.bbEspressoInk)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.bbParchment.opacity(0.94))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Color.bbEspressoInk, lineWidth: 2))
                    .padding(.top, 62)
                    .accessibilityIdentifier("deployHint")
                Spacer()
                if board.draftZone != nil, board.isBlueTurn, let selected = board.selectedBonkerId {
                    let name = BonkerRoster.definition(for: selected).name.uppercased()
                    Button("DROP \(name)") {
                        confirmDraft(board)
                    }
                    .font(.bbDisplay(16))
                    .foregroundStyle(Color.bbEspressoInk)
                    .frame(minWidth: 188, minHeight: 48)
                    .padding(.horizontal, 12)
                    .background(Color.bbGold)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.bbEspressoInk, lineWidth: 2.4)
                    )
                    .accessibilityIdentifier("confirmDeployButton")
                    .padding(.bottom, arenaBottomInset + 18)
                }
            }
        }
    }

    private func deployHint(_ board: ArenaBoardModel) -> String {
        switch board.playPhase {
        case .combat:
            return "COMBAT  ·  PATHS DIMMED"
        case .deploying:
            if board.isBlueTurn {
                let placed = Deployment.squads(for: .blue, state: board.deployment).count + 1
                if board.selectedBonkerId == nil {
                    return "PICK A CARD  ·  SQUAD \(placed) OF 3"
                }
                return board.draftZone == nil
                    ? "TAP A RING  ·  SQUAD \(placed) OF 3"
                    : "PREVIEW  ·  DRAG TO BEND PATH"
            }
            return "RED DEPLOYING"
        }
    }

    private func confirmDraft(_ board: ArenaBoardModel) {
        let redBefore = Deployment.squads(for: .red, state: board.deployment).count
        let confirmed = board.confirmDraft()
        if confirmed {
            GameAudio.shared.play(.squadDrop)
            GameAudio.shared.play(.confirm)
            GameHaptics.light()
            let redAfter = Deployment.squads(for: .red, state: board.deployment).count
            if redAfter > redBefore {
                GameAudio.shared.play(.enemyDeploy)
            }
        }
    }

    private func pathDragGesture(layout: ArenaLayout) -> some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                handleDrag(value, layout: layout, ended: false)
            }
            .onEnded { value in
                handleDrag(value, layout: layout, ended: true)
            }
    }

    @State private var dragStart: CGPoint?
    @State private var draggingPath = false

    private func handleDrag(_ value: DragGesture.Value, layout: ArenaLayout, ended: Bool) {
        if flow.phase == .combat { return }
        let point = value.location
        if ended {
            if draggingPath {
                if flow.phase == .escalation {
                    flow.endEscalationPathDrag()
                } else {
                    flow.board?.endPathDrag()
                }
            } else {
                handleTap(at: point, layout: layout)
            }
            dragStart = nil
            draggingPath = false
            return
        }
        if dragStart == nil { dragStart = value.startLocation }
        guard let start = dragStart else { return }
        if !draggingPath, hypot(point.x - start.x, point.y - start.y) >= 12 {
            let arena = layout.arenaPoint(from: start)
            if flow.phase == .escalation, flow.canDragEscalationPath {
                draggingPath = true
                flow.beginEscalationPathDrag(at: arena)
            } else if let board = flow.board, board.draftZone != nil, board.isBlueTurn {
                draggingPath = true
                board.beginPathDrag(at: arena)
            }
        }
        if draggingPath {
            let arena = layout.arenaPoint(from: point)
            if flow.phase == .escalation {
                flow.continueEscalationPathDrag(at: arena)
            } else {
                flow.board?.continuePathDrag(at: arena)
            }
        }
    }

    private func handleTap(at point: CGPoint, layout: ArenaLayout) {
        let arena = layout.arenaPoint(from: point)
        if flow.phase == .escalation {
            flow.handleEscalationTap(at: arena)
            return
        }
        guard let board = flow.board, board.isBlueTurn else { return }
        if let zone = layout.hitDeployZone(point, zones: board.availableBlueZones) {
            board.tapDeployZone(zone)
        }
    }

    private func interpolated(_ unit: CombatUnit) -> (col: Double, row: Double) {
        let alpha = flow.interpolationAlpha
        return (
            unit.prevX + (unit.x - unit.prevX) * alpha,
            unit.prevY + (unit.y - unit.prevY) * alpha
        )
    }

    private var arenaTopInset: CGFloat {
        switch flow.phase {
        case .combat, .roundResult, .matchSummary:
            return 86
        case .escalation:
            return 118
        default:
            return 78
        }
    }

    private var arenaBottomInset: CGFloat {
        switch flow.phase {
        case .deploying:
            return 188
        case .escalation:
            return 128
        default:
            return 42
        }
    }

    private func isBehindWall(col: Double, row: Double, arena: StitchedArena) -> Bool {
        let tileCol = Int(floor(col))
        let tileRow = Int(floor(row))
        // A unit standing immediately north of a wall is occluded by that wall's south face.
        let maxRow = min(arena.height - 1, tileRow + 1)
        guard tileRow + 1 <= maxRow else { return false }
        for r in (tileRow + 1)...maxRow {
            for c in max(0, tileCol - 1)...min(arena.width - 1, tileCol + 1) {
                if arena.cells[r][c].kind == .wall {
                    return true
                }
            }
        }
        return false
    }

    private var arenaSnapshot: ArenaSnapshot? {
        if flow.phase == .escalation, let state = flow.escalationViewState {
            var squads = state.squads.map {
                CartoonArenaPainter.SquadDraw(
                    squad: $0,
                    isDraft: false,
                    highlighted: state.highlightedSquadIds.contains($0.id) || state.selectedSquadId == $0.id,
                    pathOpacity: 0.88,
                    showPath: true
                )
            }
            if let preview = state.draftPreview {
                squads.append(
                    CartoonArenaPainter.SquadDraw(
                        squad: preview,
                        isDraft: true,
                        highlighted: true,
                        pathOpacity: 0.98,
                        showPath: true
                    )
                )
            }
            return ArenaSnapshot(
                arena: state.arena,
                squads: squads,
                openZones: state.placingZones,
                customBlue: state.customBlueZones,
                customRed: state.customRedZones,
                stampTiles: state.candidatePoints.map(\.coord),
                hideDeployUnits: false,
                occupancy: state.squads.map {
                    (Double($0.deployZone.col) + 0.5, Double($0.deployZone.row) + 0.5, $0.side)
                }
            )
        }
        guard let board = flow.board else { return nil }
        var squads: [CartoonArenaPainter.SquadDraw] = board.visibleSquads.map { squad in
            CartoonArenaPainter.SquadDraw(
                squad: squad,
                isDraft: false,
                highlighted: false,
                pathOpacity: board.pathOpacity(for: squad, isDraft: false),
                showPath: board.shouldDrawPath(for: squad)
            )
        }
        if let preview = board.draftPreview {
            squads.append(
                CartoonArenaPainter.SquadDraw(
                    squad: preview,
                    isDraft: true,
                    highlighted: true,
                    pathOpacity: board.pathOpacity(for: preview, isDraft: true),
                    showPath: true
                )
            )
        }
        let combat = flow.phase == .combat || flow.phase == .roundResult || flow.phase == .matchSummary
        let occupancy: [(col: Double, row: Double, side: ArenaSide)]
        if combat, let sim = flow.combatSim {
            occupancy = sim.units.filter(\.alive).map { unit in
                let pos = interpolated(unit)
                return (pos.col, pos.row, unit.side)
            }
        } else {
            occupancy = squads.map {
                (Double($0.squad.deployZone.col) + 0.5, Double($0.squad.deployZone.row) + 0.5, $0.squad.side)
            }
        }
        return ArenaSnapshot(
            arena: board.arena,
            squads: squads,
            openZones: combat ? [] : board.availableBlueZones,
            customBlue: flow.match?.customBlueDeployZones ?? [],
            customRed: flow.match?.customRedDeployZones ?? [],
            stampTiles: [],
            hideDeployUnits: combat,
            occupancy: occupancy
        )
    }
}

private struct ArenaSnapshot {
    var arena: StitchedArena
    var squads: [CartoonArenaPainter.SquadDraw]
    var openZones: [GridCoord]
    var customBlue: [GridCoord]
    var customRed: [GridCoord]
    var stampTiles: [GridCoord]
    var hideDeployUnits: Bool
    var occupancy: [(col: Double, row: Double, side: ArenaSide)]
}

/// Static CartoonArena preview used by the arena picker.
struct CartoonArenaPreview: View {
    let arena: StitchedArena
    var fogRedHalf: Bool = true

    var body: some View {
        GeometryReader { geo in
            let layout = ArenaLayout.fitting(sceneSize: geo.size)
            Canvas { context, size in
                CartoonArenaPainter.draw(
                    context: context,
                    size: size,
                    projection: layout.projection,
                    arena: arena,
                    squads: [],
                    openZones: arena.blueDeployZones,
                    customBlue: [],
                    customRed: [],
                    stampTiles: [],
                    hideUnits: true,
                    fogRedHalf: fogRedHalf
                )
                CartoonArenaPainter.drawWallLayer(
                    context: context,
                    projection: layout.projection,
                    arena: arena,
                    squads: []
                )
            }
        }
        .accessibilityLabel("Arena preview")
    }
}
