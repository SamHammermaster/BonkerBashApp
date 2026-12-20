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

        let scene = ArenaScene(size: view.bounds.size == .zero ? CGSize(width: 390, height: 844) : view.bounds.size)
        scene.scaleMode = .resizeFill
        view.presentScene(scene)
        return view
    }

    func updateUIView(_ uiView: SKView, context: Context) {
        if uiView.bounds.size != .zero {
            uiView.scene?.size = uiView.bounds.size
        }
    }
}
