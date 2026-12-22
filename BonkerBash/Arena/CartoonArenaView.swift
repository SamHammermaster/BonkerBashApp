import SwiftUI

/// SwiftUI host for the web-parity CartoonArena: Canvas map + full-size PNG units.
struct CartoonArenaView: View {
    @ObservedObject var flow: PlayNowFlow
    var reducedMotion: Bool = false

    var body: some View {
        GeometryReader { geo in
            let layout = ArenaLayout.fitting(sceneSize: geo.size)
            ZStack {
                Canvas { context, size in
                    paint(context: context, size: size, layout: layout)
                }
                .accessibilityIdentifier("arenaCartoonView")

                unitLayer(layout: layout, size: geo.size)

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
        .background(Color.bbSkyTop)
    }

    private func paint(context: GraphicsContext, size: CGSize, layout: ArenaLayout) {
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
            hideUnits: snapshot.hideDeployUnits
        )
    }

    @ViewBuilder
    private func unitLayer(layout: ArenaLayout, size: CGSize) -> some View {
        let _ = flow.combatRevision
        let _ = flow.escalationRevision
        if flow.phase == .combat || flow.phase == .roundResult || flow.phase == .matchSummary,
           let sim = flow.combatSim {
            let units = sim.units.filter { $0.alive || $0.koTimer > 0 }
                .sorted { interpolated($0).row < interpolated($1).row }
            ForEach(units, id: \.id) { unit in
                combatUnit(unit, sim: sim, layout: layout)
            }
        } else if let snapshot = arenaSnapshot, !snapshot.hideDeployUnits {
            ForEach(snapshot.squads, id: \.squad.id) { item in
                deploySquad(item, layout: layout)
            }
        }
        let _ = size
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
            reducedMotion: reducedMotion
        )
        .position(x: point.x, y: point.y - size * 0.36)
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
                    showGroundRing: false,
                    reducedMotion: reducedMotion
                )
                .position(x: point.x, y: point.y - size * 0.36)
            }
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func tileHits(layout: ArenaLayout) -> some View {
        if let board = flow.board, flow.phase == .deploying {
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
                    .font(.bbDisplay(14))
                    .foregroundStyle(Color.bbEspressoInk)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.bbParchment.opacity(0.92))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Color.bbEspressoInk, lineWidth: 2))
                    .padding(.top, 8)
                    .accessibilityIdentifier("deployHint")
                Spacer()
                if board.draftZone != nil, board.isBlueTurn {
                    Button("CONFIRM") {
                        confirmDraft(board)
                    }
                    .font(.bbDisplay(18))
                    .foregroundStyle(Color.bbEspressoInk)
                    .frame(width: 168, height: 48)
                    .background(Color.bbGold)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.bbEspressoInk, lineWidth: 2.4)
                    )
                    .accessibilityIdentifier("confirmDeployButton")
                    .padding(.bottom, 18)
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
                return board.draftZone == nil
                    ? "TAP A RING  ·  SQUAD \(placed) OF 3"
                    : "DRAG TO BEND PATH"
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
                hideDeployUnits: false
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
        return ArenaSnapshot(
            arena: board.arena,
            squads: squads,
            openZones: combat ? [] : board.availableBlueZones,
            customBlue: flow.match?.customBlueDeployZones ?? [],
            customRed: flow.match?.customRedDeployZones ?? [],
            stampTiles: [],
            hideDeployUnits: combat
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
}
