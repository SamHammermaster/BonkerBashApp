import SceneKit
import UIKit

/// Bundled Bonker PNG art, cropped to the opaque character so feet sit on the tile.
enum BonkerSpriteArt {
    private static var cache: [BonkerId: UIImage] = [:]

    static func image(for id: BonkerId) -> UIImage {
        if let cached = cache[id] {
            return cached
        }
        let name = BonkerRoster.definition(for: id).name
        let raw = ArenaAssets.image(named: name) ?? UIImage()
        let cropped = cropTransparentPadding(raw) ?? raw
        cache[id] = cropped
        return cropped
    }

    static func spriteHeight(for id: BonkerId) -> CGFloat {
        switch id {
        case .plonker, .splort:
            return 1.22
        case .bonklet:
            return 0.82
        default:
            return 1.08
        }
    }

    static func cropTransparentPadding(_ image: UIImage, alphaThreshold: UInt8 = 12) -> UIImage? {
        guard let cgImage = image.cgImage else { return nil }
        let width = cgImage.width
        let height = cgImage.height
        guard width > 0, height > 0 else { return nil }

        let bytesPerPixel = 4
        let bytesPerRow = width * bytesPerPixel
        var pixels = [UInt8](repeating: 0, count: height * bytesPerRow)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        var minX = width
        var minY = height
        var maxX = -1
        var maxY = -1
        for y in 0..<height {
            for x in 0..<width {
                let alpha = pixels[y * bytesPerRow + x * bytesPerPixel + 3]
                if alpha > alphaThreshold {
                    if x < minX { minX = x }
                    if y < minY { minY = y }
                    if x > maxX { maxX = x }
                    if y > maxY { maxY = y }
                }
            }
        }
        guard maxX >= minX, maxY >= minY else { return image }

        let pad = 2
        minX = max(0, minX - pad)
        minY = max(0, minY - pad)
        maxX = min(width - 1, maxX + pad)
        maxY = min(height - 1, maxY + pad)
        let crop = CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
        guard let cropped = cgImage.cropping(to: crop) else { return image }
        return UIImage(cgImage: cropped, scale: image.scale, orientation: image.imageOrientation)
    }
}

/// 2.5D Bonker: camera-facing PNG billboard, team ring, and elliptical ground shadow.
final class BonkerSpriteNode: SCNNode {
    let bonkerId: BonkerId
    let side: ArenaSide
    private let spriteRoot = SCNNode()
    private let spriteNode: SCNNode
    private let shadowNode: SCNNode
    private let ringNode: SCNNode
    private var walking = false
    private var facingSign: Float = 1
    private let baseScale: Float
    private var fieldDepth: Float = 1

    var spriteImage: UIImage {
        BonkerSpriteArt.image(for: bonkerId)
    }

    var usesBillboardSprite: Bool {
        spriteRoot.constraints?.contains(where: { $0 is SCNBillboardConstraint }) == true
            && spriteNode.geometry is SCNPlane
    }

    var shadowOpacity: CGFloat {
        shadowNode.opacity
    }

    init(bonkerId: BonkerId, side: ArenaSide, scale: Float = 1) {
        self.bonkerId = bonkerId
        self.side = side
        self.baseScale = scale
        self.shadowNode = BonkerSpriteNode.makeShadow(side: side)
        self.ringNode = BonkerSpriteNode.makeRing(side: side)
        self.spriteNode = BonkerSpriteNode.makeSprite(bonkerId: bonkerId)
        super.init()
        name = "bonker-\(bonkerId.rawValue)"
        addChildNode(shadowNode)
        addChildNode(ringNode)
        spriteRoot.addChildNode(spriteNode)
        let billboard = SCNBillboardConstraint()
        billboard.freeAxes = .Y
        spriteRoot.constraints = [billboard]
        addChildNode(spriteRoot)
        applyScale()
        startIdle()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func applyFieldDepth(row: Double) {
        fieldDepth = ArenaWorld.unitDepthScale(row: row)
        applyScale()
        shadowNode.opacity = ArenaWorld.unitShadowOpacity(row: row)
        let order = ArenaWorld.unitDrawOrder(row: row)
        renderingOrder = order
        shadowNode.renderingOrder = order - 2
        ringNode.renderingOrder = order - 1
        spriteRoot.renderingOrder = order
        spriteNode.renderingOrder = order
    }

    func setWalking(_ walking: Bool) {
        guard walking != self.walking else { return }
        self.walking = walking
        spriteRoot.removeAction(forKey: "gait")
        if walking {
            startWaddle()
        } else {
            startIdle()
        }
    }

    func face(deltaCol: Double, deltaRow: Double, fallback: FacingDirection) {
        let moving = hypot(deltaCol, deltaRow) > 0.02
        if moving {
            facingSign = deltaCol >= 0 ? 1 : -1
        } else {
            facingSign = fallback == .right ? 1 : -1
        }
        applyFacing()
    }

    func setHitFlash(_ on: Bool) {
        spriteNode.geometry?.firstMaterial?.multiply.contents = on
            ? UIColor(red: 1, green: 0.92, blue: 0.72, alpha: 1)
            : UIColor.white
        spriteNode.geometry?.firstMaterial?.emission.contents = on
            ? UIColor(white: 0.35, alpha: 1)
            : UIColor.black
    }

    func setAliveFade(_ fade: CGFloat) {
        opacity = fade
        shadowNode.opacity = min(shadowNode.opacity, fade)
    }

    private func applyScale() {
        let s = baseScale * fieldDepth
        scale = SCNVector3(s, s, s)
    }

    private func applyFacing() {
        let width = abs(spriteNode.scale.x) < 0.001 ? 1 : abs(spriteNode.scale.x)
        spriteNode.scale.x = facingSign * width
    }

    private func startIdle() {
        spriteRoot.removeAction(forKey: "breathe")
        let up = SCNAction.moveBy(x: 0, y: 0.045, z: 0, duration: 0.42)
        up.timingMode = .easeInEaseOut
        let down = SCNAction.moveBy(x: 0, y: -0.045, z: 0, duration: 0.42)
        down.timingMode = .easeInEaseOut
        let squash = SCNAction.sequence([
            .scale(to: 1.04, duration: 0.42),
            .scale(to: 0.97, duration: 0.42),
        ])
        spriteRoot.runAction(.repeatForever(.sequence([up, down])), forKey: "gait")
        spriteRoot.runAction(.repeatForever(squash), forKey: "breathe")
    }

    private func startWaddle() {
        spriteRoot.removeAction(forKey: "breathe")
        let hopUp = SCNAction.moveBy(x: 0, y: 0.08, z: 0, duration: 0.16)
        hopUp.timingMode = .easeOut
        let hopDown = SCNAction.moveBy(x: 0, y: -0.08, z: 0, duration: 0.16)
        hopDown.timingMode = .easeIn
        let squash = SCNAction.sequence([
            .scale(to: 1.08, duration: 0.16),
            .scale(to: 0.94, duration: 0.16),
        ])
        spriteRoot.runAction(.repeatForever(.sequence([
            .group([hopUp, squash]),
            hopDown,
        ])), forKey: "gait")
    }

    private static func makeSprite(bonkerId: BonkerId) -> SCNNode {
        let image = BonkerSpriteArt.image(for: bonkerId)
        let height = BonkerSpriteArt.spriteHeight(for: bonkerId)
        let aspect = image.size.height > 0 ? image.size.width / image.size.height : 1
        let plane = SCNPlane(width: height * aspect, height: height)
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = image
        material.transparent.contents = image
        material.transparencyMode = .aOne
        material.blendMode = .alpha
        material.isDoubleSided = true
        material.writesToDepthBuffer = false
        material.readsFromDepthBuffer = true
        plane.materials = [material]
        let node = SCNNode(geometry: plane)
        node.position = SCNVector3(0, Float(height) * 0.5, 0)
        node.castsShadow = false
        node.name = "sprite-\(bonkerId.rawValue)"
        return node
    }

    private static func makeRing(side: ArenaSide) -> SCNNode {
        let torus = SCNTorus(ringRadius: 0.28, pipeRadius: 0.035)
        torus.materials = [ArenaMaterials.unlit(ArenaPalette.teamRing(side))]
        let node = SCNNode(geometry: torus)
        node.position = SCNVector3(0, 0.03, 0)
        node.castsShadow = false
        return node
    }

    private static func makeShadow(side: ArenaSide) -> SCNNode {
        let plane = SCNPlane(width: 0.78, height: 0.46)
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = shadowImage(side: side)
        material.transparent.contents = shadowImage(side: side)
        material.transparencyMode = .aOne
        material.blendMode = .alpha
        material.writesToDepthBuffer = false
        material.isDoubleSided = true
        plane.materials = [material]
        let node = SCNNode(geometry: plane)
        node.eulerAngles.x = -.pi / 2
        node.position = SCNVector3(0.03, 0.018, 0.04)
        node.castsShadow = false
        node.name = "ground-shadow"
        return node
    }

    private static var shadowCache: [ArenaSide: UIImage] = [:]

    private static func shadowImage(side: ArenaSide) -> UIImage {
        if let cached = shadowCache[side] {
            return cached
        }
        let size = CGSize(width: 128, height: 80)
        let tint = ArenaPalette.teamShadow(side)
        let image = UIGraphicsImageRenderer(size: size).image { renderer in
            let ctx = renderer.cgContext
            ctx.clear(CGRect(origin: .zero, size: size))
            let colors = [
                tint.withAlphaComponent(0.62).cgColor,
                tint.withAlphaComponent(0.22).cgColor,
                tint.withAlphaComponent(0).cgColor,
            ] as CFArray
            let locations: [CGFloat] = [0, 0.55, 1]
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locations) else {
                return
            }
            ctx.translateBy(x: size.width * 0.5, y: size.height * 0.5)
            ctx.scaleBy(x: 1, y: size.height / size.width)
            ctx.drawRadialGradient(
                gradient,
                startCenter: .zero,
                startRadius: 0,
                endCenter: .zero,
                endRadius: size.width * 0.48,
                options: [.drawsAfterEndLocation]
            )
        }
        shadowCache[side] = image
        return image
    }
}
