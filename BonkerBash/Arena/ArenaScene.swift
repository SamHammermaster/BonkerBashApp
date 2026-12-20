import SpriteKit
import UIKit

/// Empty arena host scene. Combat rendering is owned by the scene workstream.
final class ArenaScene: SKScene {
    override func didMove(to view: SKView) {
        backgroundColor = SKColor(red: 18 / 255, green: 28 / 255, blue: 48 / 255, alpha: 1)
        scaleMode = .resizeFill
        anchorPoint = CGPoint(x: 0.5, y: 0.5)
        layoutPlaceholder()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        layoutPlaceholder()
    }

    private func layoutPlaceholder() {
        childNode(withName: "arenaPlaceholder")?.removeFromParent()

        let root = SKNode()
        root.name = "arenaPlaceholder"

        if let island = BundleImage.uiImage(named: "bonkerbashisland") {
            let texture = SKTexture(image: island)
            let sprite = SKSpriteNode(texture: texture)
            let maxWidth = size.width * 0.92
            let maxHeight = size.height * 0.62
            let scale = min(maxWidth / sprite.size.width, maxHeight / sprite.size.height)
            sprite.setScale(scale)
            sprite.position = CGPoint(x: 0, y: 24)
            root.addChild(sprite)
        }

        let label = SKLabelNode(fontNamed: "ArchivoBlack-Regular")
        label.text = "ARENA"
        label.fontSize = 28
        label.fontColor = SKColor(red: 244 / 255, green: 248 / 255, blue: 1, alpha: 1)
        label.verticalAlignmentMode = .center
        label.position = CGPoint(x: 0, y: -size.height * 0.38)
        root.addChild(label)

        addChild(root)
    }
}
