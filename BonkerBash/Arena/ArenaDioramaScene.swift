import SceneKit
import UIKit

/// SceneKit General's Diorama: tilted island, waist-high cover, 2.5D PNG squads.
final class ArenaDioramaScene {
    let scene = SCNScene()
    let cameraNode = SCNNode()
    private let islandRoot = SCNNode()
    private let terrainRoot = SCNNode()
    private let overlayRoot = SCNNode()
    private let unitRoot = SCNNode()
    private let floorHit = SCNNode()
    private var builtArenaId: String?
    private var toyNodes: [String: BonkerSpriteNode] = [:]

    static let floorCategory = 1 << 2

    init() {
        scene.background.contents = ArenaPalette.skyTop
        scene.rootNode.addChildNode(islandRoot)
        islandRoot.addChildNode(terrainRoot)
        islandRoot.addChildNode(overlayRoot)
        islandRoot.addChildNode(unitRoot)
        installLights()
        installCamera()
        installWater()
        installHitFloor()
    }

    func rebuildTerrainIfNeeded(arena: StitchedArena) {
        guard builtArenaId != arena.id else { return }
        builtArenaId = arena.id
        terrainRoot.childNodes.forEach { $0.removeFromParentNode() }
        buildIsland(arena: arena)
        buildTiles(arena: arena)
        buildSeam(arena: arena)
    }

    func syncDeploy(
        board: ArenaBoardModel
    ) {
        overlayRoot.childNodes.forEach { $0.removeFromParentNode() }
        drawDeployRings(board: board)
        drawPaths(board: board)
        syncDeployToys(board: board)
    }

    func syncEscalation(_ state: ArenaEscalationViewState) {
        overlayRoot.childNodes.forEach { $0.removeFromParentNode() }
        drawEscalationRings(state)
        for squad in state.squads {
            let selected = squad.id == state.selectedSquadId || state.highlightedSquadIds.contains(squad.id)
            overlayRoot.addChildNode(makePath(for: squad, isDraft: false, opacity: selected ? 0.98 : 0.84))
        }
        if let draft = state.draftPreview {
            overlayRoot.addChildNode(makePath(for: draft, isDraft: true, opacity: 0.98))
        }
        syncEscalationToys(state)
    }

    func syncCombat(sim: CombatSimState, alpha: Double) {
        overlayRoot.childNodes.forEach { $0.removeFromParentNode() }
        var live = Set<String>()
        for unit in sim.units {
            live.insert(unit.id)
            let x = unit.prevX + (unit.x - unit.prevX) * alpha
            let y = unit.prevY + (unit.y - unit.prevY) * alpha
            let toy = toyNodes[unit.id] ?? makeToy(id: unit.id, bonkerId: unit.bonkerId, side: unit.side, scale: Float(unit.visualScale) * 1.18)
            toy.position = ArenaWorld.worldPosition(col: x, row: y, elev: 0.12)
            toy.applyFieldDepth(row: y)
            let moving = hypot(unit.vx, unit.vy) > 0.04 && unit.alive
            toy.setWalking(moving)
            toy.face(deltaCol: unit.vx, deltaRow: unit.vy, fallback: unit.facing)
            toy.setHitFlash(unit.hitFlashTimer > 0)
            let fade: CGFloat = unit.alive ? 1 : max(0, 1 - CGFloat(unit.koTimer / 0.62))
            toy.setAliveFade(fade)
            toy.isHidden = fade <= 0.02
        }
        for shot in sim.projectiles {
            overlayRoot.addChildNode(makeProjectile(shot))
        }
        pruneToys(keeping: live)
    }

    func arenaPoint(fromScreen point: CGPoint, in view: SCNView) -> ArenaPoint? {
        let hits = view.hitTest(point, options: [
            SCNHitTestOption.searchMode: NSNumber(value: SCNHitTestSearchMode.closest.rawValue),
            SCNHitTestOption.categoryBitMask: NSNumber(value: Self.floorCategory),
            SCNHitTestOption.ignoreHiddenNodes: NSNumber(value: false),
        ])
        if let hit = hits.first {
            return ArenaWorld.arenaPoint(from: hit.worldCoordinates)
        }
        return raycastFloor(point, in: view)
    }

    private func installCamera() {
        let camera = SCNCamera()
        camera.fieldOfView = 46
        camera.zNear = 0.1
        camera.zFar = 120
        camera.wantsHDR = false
        cameraNode.camera = camera
        cameraNode.name = "diorama-camera"

        let pitch = ArenaWorld.cameraPitchDegrees * .pi / 180
        let distance: Float = 27.5
        cameraNode.position = SCNVector3(0, sin(pitch) * distance, cos(pitch) * distance)
        cameraNode.look(at: SCNVector3(0, 0.2, -0.4))
        scene.rootNode.addChildNode(cameraNode)
    }

    private func installLights() {
        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 420
        ambient.light?.color = UIColor(red: 0.78, green: 0.88, blue: 1, alpha: 1)
        scene.rootNode.addChildNode(ambient)

        let sun = SCNNode()
        sun.light = SCNLight()
        sun.light?.type = .directional
        sun.light?.intensity = 980
        sun.light?.castsShadow = true
        sun.light?.shadowMode = .deferred
        sun.light?.shadowSampleCount = 8
        sun.light?.shadowRadius = 3.2
        sun.light?.shadowColor = UIColor(white: 0.05, alpha: 0.45)
        sun.light?.automaticallyAdjustsShadowProjection = true
        sun.eulerAngles = SCNVector3(-0.95, 0.55, 0)
        scene.rootNode.addChildNode(sun)
    }

    private func installWater() {
        let water = SCNNode(geometry: SCNPlane(width: 48, height: 48))
        water.geometry?.materials = [ArenaMaterials.lambert(ArenaPalette.water)]
        water.eulerAngles.x = -.pi / 2
        water.position = SCNVector3(0, -ArenaWorld.islandThickness - 0.08, 0)
        scene.rootNode.addChildNode(water)
    }

    private func installHitFloor() {
        let plane = SCNPlane(width: 14, height: 22)
        let material = SCNMaterial()
        material.diffuse.contents = UIColor.clear
        material.transparency = 0.01
        material.writesToDepthBuffer = false
        plane.materials = [material]
        floorHit.geometry = plane
        floorHit.eulerAngles.x = -.pi / 2
        floorHit.position = SCNVector3(0, 0.01, 0)
        floorHit.categoryBitMask = Self.floorCategory
        floorHit.name = "floor-hit"
        islandRoot.addChildNode(floorHit)
    }

    private func buildIsland(arena: StitchedArena) {
        let width = CGFloat(arena.width) + 1.7
        let depth = CGFloat(arena.height) + 1.7
        let dirt = SCNNode(geometry: SCNBox(width: width, height: CGFloat(ArenaWorld.islandThickness), length: depth, chamferRadius: 0.28))
        dirt.geometry?.materials = [
            ArenaMaterials.lambert(ArenaPalette.islandDirt),
            ArenaMaterials.lambert(ArenaPalette.islandDirtDeep),
            ArenaMaterials.lambert(ArenaPalette.islandDirtDeep),
            ArenaMaterials.lambert(ArenaPalette.islandDirtDeep),
            ArenaMaterials.lambert(ArenaPalette.islandDirt),
            ArenaMaterials.lambert(ArenaPalette.islandDirtDeep),
        ]
        dirt.position = SCNVector3(0, -ArenaWorld.islandThickness * 0.5 - 0.04, 0)
        dirt.castsShadow = true
        terrainRoot.addChildNode(dirt)

        let grass = SCNNode(geometry: SCNBox(width: width + 0.22, height: 0.18, length: depth + 0.22, chamferRadius: 0.22))
        grass.geometry?.materials = [ArenaMaterials.lambert(ArenaPalette.islandGrass)]
        grass.position = SCNVector3(0, -0.07, 0)
        terrainRoot.addChildNode(grass)
    }

    private func buildTiles(arena: StitchedArena) {
        for row in 0..<arena.height {
            for col in 0..<arena.width {
                let cell = arena.cells[row][col]
                if cell.kind == .wall || !cell.walkable {
                    terrainRoot.addChildNode(makeWall(cell))
                } else {
                    terrainRoot.addChildNode(makeGround(cell))
                }
            }
        }
    }

    private func makeGround(_ cell: StitchedCell) -> SCNNode {
        let tone = abs(cell.col * 13 + cell.row * 7)
        let color = cell.isConnectorGate ? ArenaPalette.gatePad(cell.side) : ArenaPalette.ground(cell.side, tone: tone)
        let tile = SCNNode(geometry: SCNBox(width: 0.90, height: 0.10, length: 0.90, chamferRadius: 0.05))
        tile.geometry?.materials = [ArenaMaterials.lambert(color)]
        tile.position = ArenaWorld.worldPosition(col: Double(cell.col) + 0.5, row: Double(cell.row) + 0.5, elev: 0.07)
        tile.name = "tile-\(cell.col)-\(cell.row)"
        if cell.isConnectorGate {
            let chevron = SCNNode(geometry: SCNPyramid(width: 0.28, height: 0.04, length: 0.22))
            chevron.geometry?.materials = [ArenaMaterials.unlit(ArenaPalette.gateChevron(cell.side))]
            chevron.eulerAngles.x = cell.side == .blue ? 0 : .pi
            chevron.position = SCNVector3(0, 0.06, 0)
            tile.addChildNode(chevron)
        }
        return tile
    }

    private func makeWall(_ cell: StitchedCell) -> SCNNode {
        let height = CGFloat(ArenaWorld.wallHeight)
        let wall = SCNNode(geometry: SCNBox(width: 0.92, height: height, length: 0.92, chamferRadius: 0.06))
        let top = ArenaMaterials.lambert(ArenaPalette.wallTop(cell.side))
        let front = ArenaMaterials.lambert(ArenaPalette.wallFront(cell.side))
        wall.geometry?.materials = [front, front, front, front, top, front]
        wall.position = ArenaWorld.worldPosition(
            col: Double(cell.col) + 0.5,
            row: Double(cell.row) + 0.5,
            elev: Float(height) * 0.5 + 0.08
        )
        wall.castsShadow = true
        wall.name = "wall-\(cell.col)-\(cell.row)"
        return wall
    }

    private func buildSeam(arena: StitchedArena) {
        let seam = SCNNode(geometry: SCNBox(width: CGFloat(arena.width) + 0.1, height: 0.03, length: 0.08, chamferRadius: 0.01))
        seam.geometry?.materials = [ArenaMaterials.unlit(ArenaPalette.goldHi)]
        seam.position = ArenaWorld.worldPosition(col: Double(arena.width) * 0.5, row: Double(arena.seamSplitRow), elev: 0.12)
        terrainRoot.addChildNode(seam)
    }

    private func drawEscalationRings(_ state: ArenaEscalationViewState) {
        let occupied = Set(state.squads.map { "\($0.deployZone.col),\($0.deployZone.row)" })
        let placing = Set(state.placingZones.map { "\($0.col),\($0.row)" })
        var seen = Set<String>()
        let zones = state.arena.blueDeployZones + state.arena.redDeployZones + state.customBlueZones + state.customRedZones
        for zone in zones {
            let key = "\(zone.col),\(zone.row)"
            if seen.contains(key) { continue }
            seen.insert(key)
            let ring = SCNNode(geometry: SCNTorus(ringRadius: 0.34, pipeRadius: 0.035))
            let color: UIColor
            if placing.contains(key) {
                color = ArenaPalette.goldHi
            } else if occupied.contains(key) {
                color = UIColor.white.withAlphaComponent(0.55)
            } else {
                color = UIColor.white.withAlphaComponent(0.9)
            }
            ring.geometry?.materials = [ArenaMaterials.unlit(color)]
            ring.position = ArenaWorld.tileCenter(zone)
            ring.position.y = 0.15
            overlayRoot.addChildNode(ring)
        }
        for option in state.candidatePoints {
            let ring = SCNNode(geometry: SCNTorus(ringRadius: 0.40, pipeRadius: 0.05))
            ring.geometry?.materials = [ArenaMaterials.unlit(ArenaPalette.goldHi)]
            ring.position = ArenaWorld.tileCenter(option.coord)
            ring.position.y = 0.18
            overlayRoot.addChildNode(ring)
        }
    }

    private func syncEscalationToys(_ state: ArenaEscalationViewState) {
        var live = Set<String>()
        var drawn = state.squads
        if let draft = state.draftPreview {
            drawn.append(draft)
        }
        for squad in drawn {
            let formation = Self.formation(count: squad.unitCount)
            let next = squad.waypoints.dropFirst().first
            let origin = PathSmoothing.tileCenter(squad.deployZone)
            let dCol = (next?.col ?? origin.col) - origin.col
            let dRow = (next?.row ?? origin.row - 1) - origin.row
            for (index, offset) in formation.enumerated() {
                let id = "\(squad.id)-\(index)"
                live.insert(id)
                let toy = toyNodes[id] ?? makeToy(id: id, bonkerId: squad.bonkerId, side: squad.side, scale: index == 0 ? 1.28 : 1.10)
                toy.position = ArenaWorld.worldPosition(
                    col: origin.col + offset.col,
                    row: origin.row + offset.row,
                    elev: 0.12
                )
                toy.applyFieldDepth(row: origin.row + offset.row)
                toy.setWalking(false)
                toy.face(deltaCol: dCol, deltaRow: dRow, fallback: squad.side == .blue ? .right : .left)
                toy.setAliveFade(1)
                toy.isHidden = false
            }
        }
        pruneToys(keeping: live)
    }

    private func drawDeployRings(board: ArenaBoardModel) {
        let occupied = Set(board.deployment.deployedSquads.map { "\($0.deployZone.col),\($0.deployZone.row)" })
        let open = Set(board.availableBlueZones.map { "\($0.col),\($0.row)" })
        for zone in board.arena.blueDeployZones + board.arena.redDeployZones {
            let key = "\(zone.col),\(zone.row)"
            let ring = SCNNode(geometry: SCNTorus(ringRadius: 0.34, pipeRadius: 0.035))
            let color: UIColor
            if let draft = board.draftZone, draft.col == zone.col, draft.row == zone.row {
                color = ArenaPalette.goldHi
            } else if open.contains(key) {
                color = ArenaPalette.goldHi
            } else if occupied.contains(key) {
                color = UIColor.white.withAlphaComponent(0.55)
            } else {
                color = UIColor.white.withAlphaComponent(0.9)
            }
            ring.geometry?.materials = [ArenaMaterials.unlit(color)]
            ring.position = ArenaWorld.tileCenter(zone)
            ring.position.y = 0.15
            overlayRoot.addChildNode(ring)
        }
    }

    private func drawPaths(board: ArenaBoardModel) {
        for squad in board.deployment.deployedSquads where board.shouldDrawPath(for: squad) {
            overlayRoot.addChildNode(makePath(for: squad, isDraft: false, opacity: board.pathOpacity(for: squad, isDraft: false)))
        }
        if let draft = board.draftPreview {
            overlayRoot.addChildNode(makePath(for: draft, isDraft: true, opacity: board.pathOpacity(for: draft, isDraft: true)))
        }
    }

    private func makePath(for squad: DeployedSquad, isDraft: Bool, opacity: CGFloat) -> SCNNode {
        let root = SCNNode()
        let route = squad.routedPath.count >= 2 ? squad.routedPath : squad.waypoints
        guard route.count >= 2 else { return root }
        let color: UIColor
        if isDraft {
            color = ArenaPalette.draftPath
        } else if squad.side == .blue {
            color = ArenaPalette.bluePath
        } else {
            color = ArenaPalette.redPath
        }
        for index in 0..<(route.count - 1) {
            let a = route[index]
            let b = route[index + 1]
            root.addChildNode(makePathSegment(from: a, to: b, color: color, opacity: opacity, thick: isDraft ? 0.11 : 0.09))
        }
        if let tip = route.last, let prev = route.dropLast().last {
            let arrow = SCNNode(geometry: SCNCone(topRadius: 0, bottomRadius: 0.16, height: 0.28))
            arrow.geometry?.materials = [ArenaMaterials.unlit(color)]
            arrow.position = ArenaWorld.worldPosition(col: tip.col, row: tip.row, elev: 0.20)
            let dx = Float(tip.col - prev.col)
            let dz = Float(tip.row - prev.row)
            arrow.eulerAngles = SCNVector3(Float.pi / 2, atan2(dx, dz), 0)
            arrow.opacity = opacity
            root.addChildNode(arrow)
        }
        return root
    }

    private func makePathSegment(from a: ArenaPoint, to b: ArenaPoint, color: UIColor, opacity: CGFloat, thick: CGFloat) -> SCNNode {
        let dx = Float(b.col - a.col)
        let dz = Float(b.row - a.row)
        let length = max(0.05, hypot(Double(dx), Double(dz)))
        let box = SCNNode(geometry: SCNBox(width: thick, height: 0.04, length: CGFloat(length), chamferRadius: thick * 0.4))
        box.geometry?.materials = [ArenaMaterials.unlit(color)]
        box.position = ArenaWorld.worldPosition(col: (a.col + b.col) * 0.5, row: (a.row + b.row) * 0.5, elev: 0.16)
        box.eulerAngles.y = atan2(dx, dz)
        box.opacity = opacity
        return box
    }

    private func syncDeployToys(board: ArenaBoardModel) {
        var live = Set<String>()
        var drawn = board.visibleSquads
        if let draft = board.draftPreview {
            drawn.append(draft)
        }
        for squad in drawn {
            let formation = Self.formation(count: squad.unitCount)
            let next = squad.waypoints.dropFirst().first
            let origin = PathSmoothing.tileCenter(squad.deployZone)
            let dCol = (next?.col ?? origin.col) - origin.col
            let dRow = (next?.row ?? origin.row - 1) - origin.row
            for (index, offset) in formation.enumerated() {
                let id = "\(squad.id)-\(index)"
                live.insert(id)
                let toy = toyNodes[id] ?? makeToy(id: id, bonkerId: squad.bonkerId, side: squad.side, scale: index == 0 ? 1.28 : 1.10)
                toy.position = ArenaWorld.worldPosition(
                    col: origin.col + offset.col,
                    row: origin.row + offset.row,
                    elev: 0.12
                )
                toy.applyFieldDepth(row: origin.row + offset.row)
                toy.setWalking(false)
                toy.face(deltaCol: dCol, deltaRow: dRow, fallback: squad.side == .blue ? .right : .left)
                toy.setAliveFade(1)
                toy.isHidden = false
            }
        }
        pruneToys(keeping: live)
    }

    private func makeToy(id: String, bonkerId: BonkerId, side: ArenaSide, scale: Float) -> BonkerSpriteNode {
        let toy = BonkerSpriteNode(bonkerId: bonkerId, side: side, scale: scale)
        toyNodes[id] = toy
        unitRoot.addChildNode(toy)
        return toy
    }

    private func pruneToys(keeping live: Set<String>) {
        for (id, node) in toyNodes where !live.contains(id) {
            node.removeFromParentNode()
            toyNodes.removeValue(forKey: id)
        }
    }

    private func makeProjectile(_ shot: CombatProjectile) -> SCNNode {
        let node = SCNNode(geometry: SCNSphere(radius: 0.09))
        node.geometry?.materials = [ArenaMaterials.unlit(ArenaPalette.goldHi)]
        node.position = ArenaWorld.worldPosition(col: shot.x, row: shot.y, elev: 0.42)
        node.castsShadow = true
        return node
    }

    private func raycastFloor(_ point: CGPoint, in view: SCNView) -> ArenaPoint? {
        let near = view.unprojectPoint(SCNVector3(Float(point.x), Float(point.y), 0))
        let far = view.unprojectPoint(SCNVector3(Float(point.x), Float(point.y), 1))
        let dir = SCNVector3(far.x - near.x, far.y - near.y, far.z - near.z)
        guard abs(dir.y) > 0.0001 else { return nil }
        let t = (0 - near.y) / dir.y
        guard t >= 0 else { return nil }
        let world = SCNVector3(near.x + dir.x * t, 0, near.z + dir.z * t)
        return ArenaWorld.arenaPoint(from: world)
    }

    private static func formation(count: Int) -> [(col: Double, row: Double)] {
        switch max(1, count) {
        case 1:
            return [(0, 0)]
        case 2:
            return [(-0.22, 0.08), (0.22, -0.06)]
        case 3:
            return [(-0.24, 0.12), (0.24, 0.12), (0, -0.18)]
        case 4:
            return [(-0.22, 0.16), (0.22, 0.16), (-0.18, -0.16), (0.18, -0.16)]
        default:
            return [(-0.26, 0.16), (0.26, 0.16), (0, 0.02), (-0.18, -0.18), (0.18, -0.18), (0, -0.28)]
        }
    }
}
