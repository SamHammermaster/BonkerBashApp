import SpriteKit
import SwiftUI

/// SwiftUI host for the vertical SpriteKit arena. Match screens present this view.
struct ArenaSKView: UIViewRepresentable {
    var matchSeed: String = "vertical-arena-demo"

    func makeUIView(context: Context) -> SKView {
        let view = SKView()
        view.ignoresSiblingOrder = true
        view.allowsTransparency = false
        view.backgroundColor = UIColor(red: 22 / 255, green: 78 / 255, blue: 128 / 255, alpha: 1)
        view.isMultipleTouchEnabled = false

        let initial = view.bounds.size == .zero ? UIScreen.main.bounds.size : view.bounds.size
        let scene = ArenaScene(size: initial)
        scene.scaleMode = .resizeFill
        view.presentScene(scene)
        view.isUserInteractionEnabled = true
        return view
    }

    func updateUIView(_ uiView: SKView, context: Context) {
        uiView.isUserInteractionEnabled = true
        if uiView.bounds.size != .zero {
            uiView.scene?.size = uiView.bounds.size
        }
    }
}
