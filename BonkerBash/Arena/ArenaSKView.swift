import SpriteKit
import SwiftUI

struct ArenaSKView: UIViewRepresentable {
    func makeUIView(context: Context) -> SKView {
        let view = SKView()
        view.ignoresSiblingOrder = true
        view.allowsTransparency = false
        view.backgroundColor = UIColor(red: 18 / 255, green: 28 / 255, blue: 48 / 255, alpha: 1)

        let scene = ArenaScene(size: view.bounds.size == .zero ? CGSize(width: 390, height: 844) : view.bounds.size)
        scene.scaleMode = .resizeFill
        view.presentScene(scene)
        return view
    }

    func updateUIView(_ uiView: SKView, context: Context) {
        uiView.scene?.size = uiView.bounds.size
    }
}
