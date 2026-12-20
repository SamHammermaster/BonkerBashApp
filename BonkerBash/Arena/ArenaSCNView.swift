import SceneKit
import SwiftUI
import UIKit

/// SwiftUI host for the SceneKit General's Diorama match view.
struct ArenaSCNView: UIViewRepresentable {
    @ObservedObject var flow: PlayNowFlow

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> ArenaDioramaHostView {
        let host = ArenaDioramaHostView()
        context.coordinator.host = host
        host.attach(flow: flow)
        if let board = flow.board {
            host.attach(board: board)
        }
        return host
    }

    func updateUIView(_ uiView: ArenaDioramaHostView, context: Context) {
        context.coordinator.host = uiView
        uiView.attach(flow: flow)
        if let board = flow.board {
            uiView.attach(board: board)
        }
        let combatVisible = flow.phase == .combat || flow.phase == .roundResult || flow.phase == .matchSummary
        uiView.syncCombat(sim: flow.combatSim, alpha: flow.interpolationAlpha, active: combatVisible && flow.combatSim != nil)
        uiView.syncEscalation(flow.phase == .escalation ? flow.escalationViewState : nil)
        _ = flow.combatRevision
        _ = flow.escalationRevision
    }

    final class Coordinator {
        var host: ArenaDioramaHostView?
    }
}

final class ArenaDioramaHostView: UIView {
    private let scnView = SCNView()
    private let diorama = ArenaDioramaScene()
    private let titleLabel = UILabel()
    private let confirmButton = UIButton(type: .system)
    private var board: ArenaBoardModel?
    private weak var flow: PlayNowFlow?
    private var escalationState: ArenaEscalationViewState?
    private var combatSim: CombatSimState?
    private var interpolationAlpha: Double = 1
    private var combatActive = false
    private var dragStart: CGPoint?
    private var isDraggingPath = false
    private let tapSlop: CGFloat = 12

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    func attach(board: ArenaBoardModel) {
        self.board = board
        redraw()
    }

    func attach(flow: PlayNowFlow) {
        self.flow = flow
    }

    func syncCombat(sim: CombatSimState?, alpha: Double, active: Bool) {
        combatSim = sim
        interpolationAlpha = alpha
        combatActive = active
        redraw()
    }

    func syncEscalation(_ state: ArenaEscalationViewState?) {
        escalationState = state
        redraw()
    }

    private func setup() {
        backgroundColor = ArenaPalette.waterDeep
        scnView.scene = diorama.scene
        scnView.pointOfView = diorama.cameraNode
        scnView.backgroundColor = ArenaPalette.skyTop
        scnView.antialiasingMode = .multisampling4X
        scnView.autoenablesDefaultLighting = false
        scnView.allowsCameraControl = false
        scnView.isPlaying = true
        scnView.rendersContinuously = true
        scnView.accessibilityIdentifier = "arenaDioramaView"
        addSubview(scnView)

        titleLabel.font = UIFont(name: "AvenirNext-Heavy", size: 16) ?? .boldSystemFont(ofSize: 16)
        titleLabel.textColor = ArenaPalette.text
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 1
        addSubview(titleLabel)

        confirmButton.setTitle("CONFIRM", for: .normal)
        confirmButton.titleLabel?.font = UIFont(name: "AvenirNext-Heavy", size: 18) ?? .boldSystemFont(ofSize: 18)
        confirmButton.setTitleColor(ArenaPalette.ink, for: .normal)
        confirmButton.backgroundColor = ArenaPalette.gold
        confirmButton.layer.cornerRadius = 12
        confirmButton.layer.borderWidth = 2.4
        confirmButton.layer.borderColor = ArenaPalette.ink.cgColor
        confirmButton.addTarget(self, action: #selector(confirmTapped), for: .touchUpInside)
        confirmButton.accessibilityIdentifier = "confirmDeployButton"
        addSubview(confirmButton)

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTapGesture(_:)))
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.maximumNumberOfTouches = 1
        tap.require(toFail: pan)
        scnView.addGestureRecognizer(tap)
        scnView.addGestureRecognizer(pan)
        scnView.isUserInteractionEnabled = true
        isMultipleTouchEnabled = false
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        scnView.frame = bounds
        titleLabel.frame = CGRect(x: 16, y: safeAreaInsets.top + 52, width: bounds.width - 32, height: 24)
        confirmButton.frame = CGRect(x: (bounds.width - 168) / 2, y: bounds.height - safeAreaInsets.bottom - 78, width: 168, height: 48)
        redraw()
    }

    @objc private func confirmTapped() {
        let redBefore = board.map { Deployment.squads(for: .red, state: $0.deployment).count } ?? 0
        let confirmed = board?.confirmDraft() ?? false
        if confirmed {
            GameAudio.shared.play(.squadDrop)
            GameAudio.shared.play(.confirm)
            GameHaptics.light()
            let redAfter = board.map { Deployment.squads(for: .red, state: $0.deployment).count } ?? 0
            if redAfter > redBefore {
                GameAudio.shared.play(.enemyDeploy)
            }
        }
        redraw()
    }

    @objc private func handleTapGesture(_ gesture: UITapGestureRecognizer) {
        guard !combatActive, gesture.state == .ended else { return }
        if escalationState != nil {
            if let arena = diorama.arenaPoint(fromScreen: gesture.location(in: scnView), in: scnView) {
                flow?.handleEscalationTap(at: arena)
                redraw()
            }
            return
        }
        guard let board else { return }
        handleTap(at: gesture.location(in: scnView), board: board)
    }

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        guard !combatActive else { return }
        let point = gesture.location(in: scnView)
        switch gesture.state {
        case .began:
            dragStart = point
            isDraggingPath = false
        case .changed:
            guard let start = dragStart else { return }
            if escalationState != nil {
                handleEscalationPan(from: start, to: point)
                return
            }
            guard let board else { return }
            if !isDraggingPath, hypot(point.x - start.x, point.y - start.y) >= tapSlop {
                if board.draftZone != nil, board.isBlueTurn, let arena = diorama.arenaPoint(fromScreen: start, in: scnView) {
                    isDraggingPath = true
                    board.beginPathDrag(at: arena)
                    redraw()
                }
            }
            if isDraggingPath, let arena = diorama.arenaPoint(fromScreen: point, in: scnView) {
                board.continuePathDrag(at: arena)
                redraw()
            }
        case .ended, .cancelled:
            if isDraggingPath {
                if escalationState != nil {
                    flow?.endEscalationPathDrag()
                } else {
                    board?.endPathDrag()
                }
            }
            dragStart = nil
            isDraggingPath = false
            redraw()
        default:
            break
        }
    }

    private func handleEscalationPan(from start: CGPoint, to point: CGPoint) {
        guard let flow, flow.canDragEscalationPath else { return }
        if !isDraggingPath, hypot(point.x - start.x, point.y - start.y) >= tapSlop {
            if let arena = diorama.arenaPoint(fromScreen: start, in: scnView) {
                isDraggingPath = true
                flow.beginEscalationPathDrag(at: arena)
                redraw()
            }
        }
        if isDraggingPath, let arena = diorama.arenaPoint(fromScreen: point, in: scnView) {
            flow.continueEscalationPathDrag(at: arena)
            redraw()
        }
    }

    private func handleTap(at point: CGPoint, board: ArenaBoardModel) {
        guard let arena = diorama.arenaPoint(fromScreen: point, in: scnView) else { return }
        let col = Int(floor(arena.col))
        let row = Int(floor(arena.row))
        let zones = board.availableBlueZones
        if let zone = zones.first(where: { $0.col == col && $0.row == row }) {
            board.tapDeployZone(zone)
            redraw()
            return
        }
        var best: GridCoord?
        var bestDist = 1.15
        for zone in zones {
            let dx = Double(zone.col) + 0.5 - arena.col
            let dy = Double(zone.row) + 0.5 - arena.row
            let dist = hypot(dx, dy)
            if dist < bestDist {
                bestDist = dist
                best = zone
            }
        }
        if let best {
            board.tapDeployZone(best)
        }
        redraw()
    }

    private func redraw() {
        if let escalationState {
            diorama.rebuildTerrainIfNeeded(arena: escalationState.arena)
            diorama.syncEscalation(escalationState)
            titleLabel.isHidden = true
            confirmButton.isHidden = true
            return
        }
        guard let board else { return }
        diorama.rebuildTerrainIfNeeded(arena: board.arena)
        if combatActive, let sim = combatSim {
            diorama.syncCombat(sim: sim, alpha: interpolationAlpha)
            titleLabel.isHidden = true
            confirmButton.isHidden = true
        } else {
            diorama.syncDeploy(board: board)
            titleLabel.isHidden = false
            updateHud(board: board)
        }
    }

    private func updateHud(board: ArenaBoardModel) {
        switch board.playPhase {
        case .combat:
            titleLabel.text = "COMBAT  ·  PATHS DIMMED"
        case .deploying:
            if board.isBlueTurn {
                let placed = Deployment.squads(for: .blue, state: board.deployment).count + 1
                titleLabel.text = board.draftZone == nil
                    ? "TAP A RING  ·  SQUAD \(placed) OF 3"
                    : "DRAG TO BEND PATH"
            } else {
                titleLabel.text = "RED DEPLOYING"
            }
        }
        confirmButton.isHidden = !(board.draftZone != nil && board.isBlueTurn)
    }
}
