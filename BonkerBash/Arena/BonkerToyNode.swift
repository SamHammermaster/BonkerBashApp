import SceneKit
import UIKit

/// Volumetric chibi Bonker built from SceneKit primitives — body, head, feet, team ring, and ground shadow.
final class BonkerToyNode: SCNNode {
    let bonkerId: BonkerId
    private let bodyRoot = SCNNode()
    private let shadowNode: SCNNode
    private var walking = false
    private var facingSign: Float = 1

    init(bonkerId: BonkerId, side: ArenaSide, scale: Float = 1) {
        self.bonkerId = bonkerId
        self.shadowNode = BonkerToyNode.makeShadow()
        super.init()
        name = "bonker-\(bonkerId.rawValue)"
        addChildNode(shadowNode)
        addChildNode(makeRing(side: side))
        buildToy(bonkerId: bonkerId)
        addChildNode(bodyRoot)
        self.scale = SCNVector3(scale, scale, scale)
        startIdle()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setWalking(_ walking: Bool) {
        guard walking != self.walking else { return }
        self.walking = walking
        bodyRoot.removeAction(forKey: "gait")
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
            let yaw = atan2(Float(deltaCol), Float(-deltaRow))
            bodyRoot.eulerAngles.y = yaw
        } else {
            facingSign = fallback == .right ? 1 : -1
            bodyRoot.eulerAngles.y = facingSign > 0 ? 0.35 : -0.35
        }
    }

    func setHitFlash(_ on: Bool) {
        bodyRoot.enumerateChildNodes { node, _ in
            node.geometry?.firstMaterial?.emission.contents = on ? UIColor.white : UIColor.black
        }
    }

    func setAliveFade(_ fade: CGFloat) {
        opacity = fade
        shadowNode.opacity = fade
    }

    private func startIdle() {
        let up = SCNAction.moveBy(x: 0, y: 0.045, z: 0, duration: 0.42)
        up.timingMode = .easeInEaseOut
        let down = SCNAction.moveBy(x: 0, y: -0.045, z: 0, duration: 0.42)
        down.timingMode = .easeInEaseOut
        let squash = SCNAction.sequence([
            .scale(to: 1.04, duration: 0.42),
            .scale(to: 0.97, duration: 0.42),
        ])
        bodyRoot.runAction(.repeatForever(.sequence([up, down])), forKey: "gait")
        bodyRoot.runAction(.repeatForever(squash), forKey: "breathe")
    }

    private func startWaddle() {
        bodyRoot.removeAction(forKey: "breathe")
        let hopUp = SCNAction.moveBy(x: 0, y: 0.08, z: 0, duration: 0.16)
        hopUp.timingMode = .easeOut
        let hopDown = SCNAction.moveBy(x: 0, y: -0.08, z: 0, duration: 0.16)
        hopDown.timingMode = .easeIn
        let leanL = SCNAction.rotateBy(x: 0, y: 0, z: 0.12, duration: 0.16)
        let leanR = SCNAction.rotateBy(x: 0, y: 0, z: -0.12, duration: 0.16)
        bodyRoot.runAction(.repeatForever(.sequence([
            .group([hopUp, leanL]),
            .group([hopDown, leanR]),
        ])), forKey: "gait")
    }

    private func buildToy(bonkerId: BonkerId) {
        let bodyColor = ArenaPalette.toyBody(bonkerId)
        let accent = ArenaPalette.toyAccent(bonkerId)
        let bodyRadius: CGFloat
        let headRadius: CGFloat
        switch bonkerId {
        case .plonker:
            bodyRadius = 0.28
            headRadius = 0.22
        case .splort:
            bodyRadius = 0.30
            headRadius = 0.20
        case .bonklet:
            bodyRadius = 0.20
            headRadius = 0.18
        default:
            bodyRadius = 0.24
            headRadius = 0.22
        }

        let body = SCNNode(geometry: SCNSphere(radius: bodyRadius))
        body.geometry?.materials = [ArenaMaterials.lambert(bodyColor)]
        body.position = SCNVector3(0, Float(bodyRadius) + 0.08, 0)
        body.castsShadow = true
        bodyRoot.addChildNode(body)

        let belly = SCNNode(geometry: SCNSphere(radius: bodyRadius * 0.62))
        belly.geometry?.materials = [ArenaMaterials.lambert(accent)]
        belly.position = SCNVector3(0, Float(bodyRadius) * 0.72, Float(bodyRadius) * 0.42)
        belly.scale = SCNVector3(1.05, 0.85, 0.7)
        bodyRoot.addChildNode(belly)

        let head = SCNNode(geometry: SCNSphere(radius: headRadius))
        head.geometry?.materials = [ArenaMaterials.lambert(bodyColor)]
        head.position = SCNVector3(0, Float(bodyRadius) * 2 + Float(headRadius) * 0.35, 0.02)
        head.castsShadow = true
        bodyRoot.addChildNode(head)

        addEyes(to: head, radius: headRadius)
        addFeet(bodyRadius: bodyRadius, color: accent)
        addSignature(bonkerId: bonkerId, head: head, body: body, accent: accent)
    }

    private func addEyes(to head: SCNNode, radius: CGFloat) {
        for sign: Float in [-1, 1] {
            let white = SCNNode(geometry: SCNSphere(radius: radius * 0.28))
            white.geometry?.materials = [ArenaMaterials.lambert(.white)]
            white.position = SCNVector3(sign * Float(radius) * 0.38, Float(radius) * 0.08, Float(radius) * 0.78)
            head.addChildNode(white)

            let pupil = SCNNode(geometry: SCNSphere(radius: radius * 0.14))
            pupil.geometry?.materials = [ArenaMaterials.lambert(ArenaPalette.ink)]
            pupil.position = SCNVector3(0, 0, Float(radius) * 0.18)
            white.addChildNode(pupil)
        }

        let brow = SCNNode(geometry: SCNBox(width: radius * 0.9, height: radius * 0.08, length: radius * 0.12, chamferRadius: 0.02))
        brow.geometry?.materials = [ArenaMaterials.lambert(ArenaPalette.ink)]
        brow.position = SCNVector3(0, Float(radius) * 0.38, Float(radius) * 0.72)
        head.addChildNode(brow)
    }

    private func addFeet(bodyRadius: CGFloat, color: UIColor) {
        for sign: Float in [-1, 1] {
            let foot = SCNNode(geometry: SCNSphere(radius: bodyRadius * 0.32))
            foot.geometry?.materials = [ArenaMaterials.lambert(color)]
            foot.scale = SCNVector3(1.15, 0.55, 1.35)
            foot.position = SCNVector3(sign * Float(bodyRadius) * 0.55, Float(bodyRadius) * 0.22, 0.04)
            foot.castsShadow = true
            bodyRoot.addChildNode(foot)
        }
    }

    private func addSignature(bonkerId: BonkerId, head: SCNNode, body: SCNNode, accent: UIColor) {
        switch bonkerId {
        case .grumple:
            for i in 0..<3 {
                let spike = SCNNode(geometry: SCNCone(topRadius: 0.01, bottomRadius: 0.06, height: 0.16))
                spike.geometry?.materials = [ArenaMaterials.lambert(ArenaPalette.toyBody(.grumple))]
                spike.position = SCNVector3(Float(i - 1) * 0.08, 0.22, -0.02)
                head.addChildNode(spike)
            }
        case .plonker:
            let shell = SCNNode(geometry: SCNSphere(radius: 0.30))
            shell.geometry?.materials = [ArenaMaterials.lambert(accent)]
            shell.scale = SCNVector3(1.15, 0.72, 1.2)
            shell.position = SCNVector3(0, 0.18, -0.12)
            shell.castsShadow = true
            body.addChildNode(shell)
        case .pricklet:
            let bloom = SCNNode(geometry: SCNSphere(radius: 0.12))
            bloom.geometry?.materials = [ArenaMaterials.lambert(accent)]
            bloom.position = SCNVector3(0, 0.22, 0)
            head.addChildNode(bloom)
            for i in 0..<5 {
                let petal = SCNNode(geometry: SCNSphere(radius: 0.07))
                petal.geometry?.materials = [ArenaMaterials.lambert(accent)]
                let angle = Float(i) / 5 * Float.pi * 2
                petal.position = SCNVector3(cos(angle) * 0.12, 0.20, sin(angle) * 0.12)
                head.addChildNode(petal)
            }
        case .splort:
            body.scale = SCNVector3(1.12, 0.92, 1.12)
        case .bonklet:
            for sign: Float in [-1, 1] {
                let horn = SCNNode(geometry: SCNCone(topRadius: 0.01, bottomRadius: 0.05, height: 0.14))
                horn.geometry?.materials = [ArenaMaterials.lambert(accent)]
                horn.position = SCNVector3(sign * 0.12, 0.18, 0)
                horn.eulerAngles.z = sign * -0.4
                head.addChildNode(horn)
            }
        }
    }

    private func makeRing(side: ArenaSide) -> SCNNode {
        let torus = SCNTorus(ringRadius: 0.28, pipeRadius: 0.035)
        torus.materials = [ArenaMaterials.lambert(ArenaPalette.teamRing(side))]
        let node = SCNNode(geometry: torus)
        node.position = SCNVector3(0, 0.03, 0)
        return node
    }

    private static func makeShadow() -> SCNNode {
        let plane = SCNPlane(width: 0.62, height: 0.40)
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = UIColor(white: 0.06, alpha: 0.48)
        material.writesToDepthBuffer = false
        material.isDoubleSided = true
        plane.materials = [material]
        let node = SCNNode(geometry: plane)
        node.eulerAngles.x = -.pi / 2
        node.position = SCNVector3(0.04, 0.015, 0.05)
        node.renderingOrder = -2
        return node
    }
}
