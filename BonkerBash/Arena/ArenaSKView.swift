import SpriteKit
import SwiftUI

/// SwiftUI host for the vertical SpriteKit arena. Match screens present this view.
struct ArenaSKView: UIViewRepresentable {
    @ObservedObject var flow: PlayNowFlow

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> SKView {
        let view = SKView()
        view.ignoresSiblingOrder = true
        view.allowsTransparency = false
        view.backgroundColor = UIColor(red: 22 / 255, green: 78 / 255, blue: 128 / 255, alpha: 1)
        view.isMultipleTouchEnabled = false

        let initial = view.bounds.size == .zero ? UIScreen.main.bounds.size : view.bounds.size
        let scene = ArenaScene(size: initial)
        scene.scaleMode = .resizeFill
        if let board = flow.board {
            scene.attach(board: board)
        }
        view.presentScene(scene)
        view.isUserInteractionEnabled = true
        context.coordinator.scene = scene
        return view
    }

    func updateUIView(_ uiView: SKView, context: Context) {
        uiView.isUserInteractionEnabled = true
        if uiView.bounds.size != .zero {
            uiView.scene?.size = uiView.bounds.size
        }
        guard let scene = context.coordinator.scene ?? (uiView.scene as? ArenaScene) else { return }
        context.coordinator.scene = scene
        if let board = flow.board {
            scene.attach(board: board)
        }
        let combatVisible = flow.phase == .combat || flow.phase == .roundResult || flow.phase == .matchSummary
        scene.syncCombat(sim: flow.combatSim, alpha: flow.interpolationAlpha, active: combatVisible && flow.combatSim != nil)
        _ = flow.combatRevision
    }

    final class Coordinator {
        var scene: ArenaScene?
    }
}
