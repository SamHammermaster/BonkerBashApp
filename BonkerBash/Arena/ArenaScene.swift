import SpriteKit
import UIKit

final class ArenaScene: SKScene {
    private var board = ArenaBoardModel()
    private var combatSim: CombatSimState?
    private var interpolationAlpha: Double = 1
    private var combatActive = false
    private var layout = ArenaLayout.fitting(sceneSize: CGSize(width: 390, height: 844))
    private let world = SKNode()
    private let hud = SKNode()
    private var dragStart: CGPoint?
    private var isDraggingPath = false
    private let tapSlop: CGFloat = 12

    func attach(board: ArenaBoardModel) {
        self.board = board
        board.onChange = { [weak self] in
            self?.redraw()
        }
        if view != nil {
            redraw()
        }
    }

    func syncCombat(sim: CombatSimState?, alpha: Double, active: Bool) {
        combatSim = sim
        interpolationAlpha = alpha
        combatActive = active
        if view != nil {
            redraw()
        }
    }

    override func didMove(to view: SKView) {
        backgroundColor = ArenaPalette.waterDeep
        scaleMode = .resizeFill
        anchorPoint = .zero
        isUserInteractionEnabled = true
        if world.parent == nil { addChild(world) }
        if hud.parent == nil { addChild(hud) }
        board.onChange = { [weak self] in
            self?.redraw()
        }
        relayout()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        relayout()
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !combatActive, let touch = touches.first else { return }
        refreshLayout()
        let point = touch.location(in: self)
        dragStart = point
        isDraggingPath = false
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !combatActive, let touch = touches.first, let start = dragStart else { return }
        refreshLayout()
        let point = touch.location(in: self)
        if !isDraggingPath, hypot(point.x - start.x, point.y - start.y) >= tapSlop {
            if board.draftZone != nil, board.isBlueTurn, layout.boardRect.insetBy(dx: -8, dy: -8).contains(start) {
                isDraggingPath = true
                board.beginPathDrag(at: layout.arenaPoint(from: start))
            }
        }
        if isDraggingPath {
            board.continuePathDrag(at: layout.arenaPoint(from: point))
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !combatActive, let touch = touches.first else { return }
        refreshLayout()
        let point = touch.location(in: self)
        defer {
            dragStart = nil
            isDraggingPath = false
        }
        if isDraggingPath {
            board.endPathDrag()
            return
        }
        if confirmButtonContains(point) {
            _ = board.confirmDraft()
            return
        }
        if let zone = layout.hitDeployZone(point, zones: board.availableBlueZones) {
            board.tapDeployZone(zone)
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        if isDraggingPath {
            board.endPathDrag()
        }
        dragStart = nil
        isDraggingPath = false
    }

    private func refreshLayout() {
        guard size.width > 1, size.height > 1 else { return }
        layout = ArenaLayout.fitting(sceneSize: size)
    }

    private func relayout() {
        refreshLayout()
        guard size.width > 1, size.height > 1 else { return }
        redraw()
    }

    private func redraw() {
        world.removeAllChildren()
        hud.removeAllChildren()
        drawBackdrop()
        drawIsland()
        drawTiles()
        drawSeam()
        if combatActive {
            drawPaths()
            drawCombatUnits()
            drawProjectiles()
        } else {
            drawDeployRings()
            drawPaths()
            drawSquads()
            drawHud()
        }
    }

    private func drawBackdrop() {
        let sky = SKSpriteNode(color: ArenaPalette.skyTop, size: size)
        sky.anchorPoint = .zero
        sky.position = .zero
        sky.zPosition = -20
        world.addChild(sky)

        let water = SKSpriteNode(color: ArenaPalette.water, size: CGSize(width: size.width, height: size.height * 0.72))
        water.anchorPoint = .zero
        water.position = .zero
        water.zPosition = -19
        world.addChild(water)
    }

    private func drawIsland() {
        let boardRect = layout.boardRect
        let islandRect = boardRect.insetBy(dx: -layout.tileSize * 0.85, dy: -layout.tileSize * 0.7)

        if let texture = ArenaAssets.texture(named: "bonkerbashisland") {
            let sprite = SKSpriteNode(texture: texture)
            let scale = max(islandRect.width / sprite.size.width, islandRect.height / sprite.size.height) * 1.08
            sprite.setScale(scale)
            sprite.position = CGPoint(x: boardRect.midX, y: boardRect.midY - layout.tileSize * 0.15)
            sprite.zPosition = -12
            sprite.alpha = 0.95
            world.addChild(sprite)
        }

        let dirt = SKShapeNode(ellipseIn: islandRect.insetBy(dx: -10, dy: -18))
        dirt.fillColor = ArenaPalette.islandDirt
        dirt.strokeColor = ArenaPalette.ink
        dirt.lineWidth = 4
        dirt.zPosition = -11
        world.addChild(dirt)

        let grass = SKShapeNode(ellipseIn: islandRect.insetBy(dx: 6, dy: 4))
        grass.fillColor = ArenaPalette.islandGrass
        grass.strokeColor = .clear
        grass.zPosition = -10
        world.addChild(grass)
    }

    private func drawTiles() {
        let arena = board.arena
        for row in 0..<arena.height {
            for col in 0..<arena.width {
                let cell = arena.cells[row][col]
                let rect = layout.tileRect(col: col, row: row)
                if cell.kind == .wall || !cell.walkable {
                    drawWall(cell: cell, rect: rect)
                } else {
                    drawGround(cell: cell, rect: rect)
                }
            }
        }
    }

    private func drawGround(cell: StitchedCell, rect: CGRect) {
        let tone = abs(cell.col * 13 + cell.row * 7)
        let tile = SKShapeNode(rect: rect.insetBy(dx: 0.6, dy: 0.6), cornerRadius: 3)
        tile.fillColor = cell.isConnectorGate ? ArenaPalette.gatePad(cell.side) : ArenaPalette.ground(cell.side, tone: tone)
        tile.strokeColor = ArenaPalette.mortar(cell.side)
        tile.lineWidth = 1.2
        tile.zPosition = 1
        world.addChild(tile)

        if cell.isConnectorGate {
            let chevron = gateChevron(in: rect, pointingUp: cell.side == .blue)
            chevron.strokeColor = ArenaPalette.gateChevron(cell.side)
            chevron.lineWidth = 2.6
            chevron.lineCap = .round
            chevron.lineJoin = .round
            chevron.fillColor = .clear
            chevron.zPosition = 2
            world.addChild(chevron)
        }
    }

    private func drawWall(cell: StitchedCell, rect: CGRect) {
        let shadow = SKShapeNode(rect: rect.offsetBy(dx: 2.2, dy: -2.4), cornerRadius: 3)
        shadow.fillColor = ArenaPalette.ink.withAlphaComponent(0.28)
        shadow.strokeColor = .clear
        shadow.zPosition = 2
        world.addChild(shadow)

        let body = SKShapeNode(rect: rect.insetBy(dx: 1.2, dy: 1.2), cornerRadius: 3)
        body.fillColor = ArenaPalette.wallFront(cell.side)
        body.strokeColor = ArenaPalette.ink
        body.lineWidth = 2
        body.zPosition = 3
        world.addChild(body)

        let top = SKShapeNode(rect: rect.insetBy(dx: 3.2, dy: 3.2).offsetBy(dx: 0, dy: 1.4), cornerRadius: 2)
        top.fillColor = ArenaPalette.wallTop(cell.side)
        top.strokeColor = .clear
        top.zPosition = 4
        world.addChild(top)
    }

    private func drawSeam() {
        let y = layout.scenePoint(col: 0, row: Double(board.arena.seamSplitRow)).y
        let path = CGMutablePath()
        path.move(to: CGPoint(x: layout.origin.x, y: y))
        path.addLine(to: CGPoint(x: layout.origin.x + layout.boardSize.width, y: y))
        let seam = SKShapeNode(path: path)
        seam.strokeColor = ArenaPalette.goldHi
        seam.lineWidth = 3
        seam.zPosition = 5
        world.addChild(seam)
    }

    private func drawDeployRings() {
        let occupied = Set(board.deployment.deployedSquads.map { "\($0.deployZone.col),\($0.deployZone.row)" })
        let open = Set(board.availableBlueZones.map { "\($0.col),\($0.row)" })
        let zones = board.arena.blueDeployZones + board.arena.redDeployZones
        for zone in zones {
            let key = "\(zone.col),\(zone.row)"
            let center = layout.tileCenter(zone)
            let radius = layout.tileSize * 0.40
            let ring = SKShapeNode(circleOfRadius: radius)
            ring.position = center
            ring.fillColor = SKColor.white.withAlphaComponent(0.12)
            ring.lineWidth = 2.6
            ring.zPosition = 6

            if let draft = board.draftZone, draft.col == zone.col, draft.row == zone.row {
                ring.strokeColor = ArenaPalette.goldHi
                ring.lineWidth = 3.4
            } else if open.contains(key) {
                ring.strokeColor = ArenaPalette.goldHi
                let pulse = SKShapeNode(circleOfRadius: radius + 5)
                pulse.position = center
                pulse.strokeColor = ArenaPalette.gold.withAlphaComponent(0.85)
                pulse.fillColor = ArenaPalette.goldHi.withAlphaComponent(0.16)
                pulse.lineWidth = 2
                pulse.zPosition = 5.5
                pulse.run(.repeatForever(.sequence([
                    .group([.scale(to: 1.08, duration: 0.55), .fadeAlpha(to: 0.45, duration: 0.55)]),
                    .group([.scale(to: 1.0, duration: 0.55), .fadeAlpha(to: 1.0, duration: 0.55)]),
                ])))
                world.addChild(pulse)
            } else if occupied.contains(key) {
                ring.strokeColor = SKColor.white.withAlphaComponent(0.55)
            } else {
                ring.strokeColor = SKColor.white.withAlphaComponent(0.9)
            }
            world.addChild(ring)
        }
    }

    private func drawPaths() {
        for squad in board.deployment.deployedSquads where board.shouldDrawPath(for: squad) {
            drawPath(for: squad, isDraft: false, opacity: board.pathOpacity(for: squad, isDraft: false))
        }
        if let draft = board.draftPreview {
            drawPath(for: draft, isDraft: true, opacity: board.pathOpacity(for: draft, isDraft: true))
        }
    }

    private func drawPath(for squad: DeployedSquad, isDraft: Bool, opacity: CGFloat) {
        let route = squad.routedPath.count >= 2 ? squad.routedPath : squad.waypoints
        let points = route.map { layout.scenePoint($0) }
        guard points.count >= 2 else { return }

        let cgPath = CGMutablePath()
        cgPath.move(to: points[0])
        for point in points.dropFirst() {
            cgPath.addLine(to: point)
        }

        let casingColor: SKColor
        let strokeColor: SKColor
        if isDraft {
            casingColor = ArenaPalette.ink
            strokeColor = ArenaPalette.draftPath
        } else if squad.side == .blue {
            casingColor = ArenaPalette.bluePathCasing
            strokeColor = ArenaPalette.bluePath
        } else {
            casingColor = ArenaPalette.redPathCasing
            strokeColor = ArenaPalette.redPath
        }

        let casing = SKShapeNode(path: cgPath)
        casing.strokeColor = casingColor
        casing.lineWidth = isDraft ? 11 : 9.5
        casing.lineCap = .round
        casing.lineJoin = .round
        casing.fillColor = .clear
        casing.alpha = opacity
        casing.zPosition = 7
        world.addChild(casing)

        let stroke = SKShapeNode(path: cgPath)
        stroke.strokeColor = strokeColor
        stroke.lineWidth = isDraft ? 6.5 : 5.4
        stroke.lineCap = .round
        stroke.lineJoin = .round
        stroke.fillColor = .clear
        stroke.alpha = opacity
        stroke.zPosition = 8
        world.addChild(stroke)

        if !combatActive && board.playPhase != .combat {
            for waypoint in squad.waypoints.dropFirst().dropLast() {
                let bead = SKShapeNode(circleOfRadius: 4.4)
                bead.position = layout.scenePoint(waypoint)
                bead.fillColor = .white
                bead.strokeColor = ArenaPalette.ink
                bead.lineWidth = 1.8
                bead.alpha = opacity
                bead.zPosition = 9
                world.addChild(bead)
            }
        }

        let tip = points[points.count - 1]
        let prev = points[points.count - 2]
        let arrow = arrowHead(tip: tip, previous: prev, size: isDraft ? 15 : 13)
        arrow.fillColor = strokeColor
        arrow.strokeColor = ArenaPalette.ink
        arrow.lineWidth = 2
        arrow.alpha = opacity
        arrow.zPosition = 9
        world.addChild(arrow)
    }

    private func drawSquads() {
        var drawn = board.visibleSquads
        if let draft = board.draftPreview {
            drawn.append(draft)
        }
        for squad in drawn {
            drawSquadMarker(squad, isDraft: squad.id == "draft-blue")
        }
    }

    private func drawSquadMarker(_ squad: DeployedSquad, isDraft: Bool) {
        let center = layout.tileCenter(squad.deployZone)
        let radius = layout.tileSize * 0.38

        let ring = SKShapeNode(circleOfRadius: radius)
        ring.position = center
        ring.fillColor = ArenaPalette.teamRing(squad.side).withAlphaComponent(0.28)
        ring.strokeColor = isDraft ? ArenaPalette.goldHi : ArenaPalette.teamRing(squad.side)
        ring.lineWidth = 3
        ring.zPosition = 10
        world.addChild(ring)

        let tokenName = squad.bonkerId.rawValue.capitalized
        if let texture = ArenaAssets.texture(named: tokenName) ?? ArenaAssets.texture(named: squad.bonkerId.rawValue) {
            let sprite = SKSpriteNode(texture: texture)
            let side = radius * 1.7
            sprite.size = CGSize(width: side, height: side)
            sprite.position = center
            sprite.zPosition = 11
            world.addChild(sprite)
        } else {
            let disc = SKShapeNode(circleOfRadius: radius * 0.72)
            disc.position = center
            disc.fillColor = ArenaPalette.navy
            disc.strokeColor = ArenaPalette.ink
            disc.lineWidth = 1.6
            disc.zPosition = 11
            world.addChild(disc)

            let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
            label.text = String(squad.bonkerId.rawValue.prefix(1)).uppercased()
            label.fontSize = max(11, layout.tileSize * 0.38)
            label.fontColor = ArenaPalette.text
            label.verticalAlignmentMode = .center
            label.horizontalAlignmentMode = .center
            label.position = center
            label.zPosition = 12
            world.addChild(label)
        }

        let count = SKLabelNode(fontNamed: "AvenirNext-Bold")
        count.text = "\(squad.unitCount)"
        count.fontSize = max(9, layout.tileSize * 0.24)
        count.fontColor = ArenaPalette.ink
        count.verticalAlignmentMode = .center
        count.position = CGPoint(x: center.x + radius * 0.72, y: center.y - radius * 0.72)
        count.zPosition = 13
        world.addChild(count)
    }

    private func drawCombatUnits() {
        guard let sim = combatSim else { return }
        let alpha = interpolationAlpha
        for unit in sim.units {
            let x = unit.prevX + (unit.x - unit.prevX) * alpha
            let y = unit.prevY + (unit.y - unit.prevY) * alpha
            let center = layout.scenePoint(col: x, row: y)
            let radius = layout.tileSize * 0.28 * CGFloat(unit.visualScale)
            let fade = unit.alive ? 1 : max(0, 1 - CGFloat(unit.koTimer / 0.62))
            if fade <= 0.02 { continue }

            let ring = SKShapeNode(circleOfRadius: radius)
            ring.position = center
            ring.fillColor = ArenaPalette.teamRing(unit.side).withAlphaComponent(0.28)
            ring.strokeColor = ArenaPalette.teamRing(unit.side)
            ring.lineWidth = 2.4
            ring.alpha = fade
            ring.zPosition = 10
            world.addChild(ring)

            let tokenName = unit.bonkerId.rawValue.capitalized
            if let texture = ArenaAssets.texture(named: tokenName) ?? ArenaAssets.texture(named: unit.bonkerId.rawValue) {
                let sprite = SKSpriteNode(texture: texture)
                let side = radius * 1.85
                sprite.size = CGSize(width: side, height: side)
                sprite.position = center
                sprite.alpha = fade
                sprite.zPosition = 11
                world.addChild(sprite)
            }

            let hpWidth = radius * 2.1
            let hpBack = SKShapeNode(rectOf: CGSize(width: hpWidth, height: 4), cornerRadius: 1.5)
            hpBack.position = CGPoint(x: center.x, y: center.y + radius + 6)
            hpBack.fillColor = ArenaPalette.ink.withAlphaComponent(0.7)
            hpBack.strokeColor = .clear
            hpBack.alpha = fade
            hpBack.zPosition = 12
            world.addChild(hpBack)

            let pct = unit.maxHp > 0 ? max(0, min(1, unit.hp / unit.maxHp)) : 0
            let hpFill = SKShapeNode(rectOf: CGSize(width: max(1, hpWidth * CGFloat(pct)), height: 3), cornerRadius: 1)
            hpFill.position = CGPoint(x: center.x - hpWidth * CGFloat(1 - pct) / 2, y: center.y + radius + 6)
            hpFill.fillColor = unit.side == .blue ? ArenaPalette.bluePath : ArenaPalette.redPath
            hpFill.strokeColor = .clear
            hpFill.alpha = fade
            hpFill.zPosition = 13
            world.addChild(hpFill)
        }
    }

    private func drawProjectiles() {
        guard let sim = combatSim else { return }
        for shot in sim.projectiles {
            let node = SKShapeNode(circleOfRadius: max(3, layout.tileSize * 0.08))
            node.position = layout.scenePoint(col: shot.x, row: shot.y)
            node.fillColor = ArenaPalette.goldHi
            node.strokeColor = ArenaPalette.ink
            node.lineWidth = 1
            node.zPosition = 14
            world.addChild(node)
        }
    }

    private func drawHud() {
        let title = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        title.fontSize = 16
        title.fontColor = ArenaPalette.text
        title.horizontalAlignmentMode = .center
        title.verticalAlignmentMode = .center
        title.position = CGPoint(x: size.width / 2, y: size.height - 118)
        title.zPosition = 30
        switch board.playPhase {
        case .combat:
            title.text = "COMBAT  ·  PATHS DIMMED"
        case .deploying:
            if board.isBlueTurn {
                let placed = Deployment.squads(for: .blue, state: board.deployment).count + 1
                title.text = board.draftZone == nil
                    ? "TAP A RING  ·  SQUAD \(placed) OF 3"
                    : "DRAG TO BEND PATH"
            } else {
                title.text = "RED DEPLOYING"
            }
        }
        hud.addChild(title)

        if board.draftZone != nil, board.isBlueTurn {
            let button = SKShapeNode(rectOf: CGSize(width: 168, height: 48), cornerRadius: 12)
            button.name = "confirmDeploy"
            button.fillColor = ArenaPalette.gold
            button.strokeColor = ArenaPalette.ink
            button.lineWidth = 2.4
            button.position = CGPoint(x: size.width / 2, y: 54)
            button.zPosition = 30
            hud.addChild(button)

            let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
            label.text = "CONFIRM"
            label.fontSize = 18
            label.fontColor = ArenaPalette.ink
            label.verticalAlignmentMode = .center
            label.position = button.position
            label.zPosition = 31
            hud.addChild(label)
        }
    }

    private func confirmButtonContains(_ point: CGPoint) -> Bool {
        guard board.draftZone != nil, board.isBlueTurn else { return false }
        let rect = CGRect(x: size.width / 2 - 84, y: 30, width: 168, height: 48)
        return rect.contains(point)
    }

    private func gateChevron(in rect: CGRect, pointingUp: Bool) -> SKShapeNode {
        let path = CGMutablePath()
        let cx = rect.midX
        let cy = rect.midY
        let dx = rect.width * 0.18
        let dy = rect.height * 0.16
        if pointingUp {
            path.move(to: CGPoint(x: cx - dx, y: cy - dy))
            path.addLine(to: CGPoint(x: cx, y: cy + dy))
            path.addLine(to: CGPoint(x: cx + dx, y: cy - dy))
        } else {
            path.move(to: CGPoint(x: cx - dx, y: cy + dy))
            path.addLine(to: CGPoint(x: cx, y: cy - dy))
            path.addLine(to: CGPoint(x: cx + dx, y: cy + dy))
        }
        return SKShapeNode(path: path)
    }

    private func arrowHead(tip: CGPoint, previous: CGPoint, size: CGFloat) -> SKShapeNode {
        let angle = atan2(tip.y - previous.y, tip.x - previous.x)
        let left = CGPoint(
            x: tip.x - size * cos(angle - .pi / 7),
            y: tip.y - size * sin(angle - .pi / 7)
        )
        let right = CGPoint(
            x: tip.x - size * cos(angle + .pi / 7),
            y: tip.y - size * sin(angle + .pi / 7)
        )
        let path = CGMutablePath()
        path.move(to: tip)
        path.addLine(to: left)
        path.addLine(to: right)
        path.closeSubpath()
        return SKShapeNode(path: path)
    }
}
