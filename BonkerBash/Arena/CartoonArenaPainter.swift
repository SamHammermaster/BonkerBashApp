import SwiftUI
import UIKit

/// Draws the web `CartoonArenaView` stone island with SwiftUI Canvas.
enum CartoonArenaPainter {
    static let wallElev: Double = 2.55
    static let rimElev: Double = 0.44
    static let rim: Double = 0.46

    struct SquadDraw: Equatable {
        var squad: DeployedSquad
        var isDraft: Bool
        var highlighted: Bool
        var pathOpacity: CGFloat
        var showPath: Bool
    }

    static func draw(
        context: GraphicsContext,
        size: CGSize,
        projection: ArenaProjection,
        arena: StitchedArena,
        squads: [SquadDraw],
        openZones: [GridCoord],
        customBlue: [GridCoord],
        customRed: [GridCoord],
        stampTiles: [GridCoord],
        hideUnits: Bool,
        fogRedHalf: Bool = false,
        occupancy: [(col: Double, row: Double, side: ArenaSide)] = []
    ) {
        var ctx = context
        drawSky(ctx: &ctx, size: size)
        drawSouthCliff(ctx: &ctx, projection: projection, arena: arena)
        drawPerimeter(ctx: &ctx, projection: projection, arena: arena)
        drawPavers(ctx: &ctx, projection: projection, arena: arena)
        drawCustomZones(ctx: &ctx, projection: projection, zones: customBlue, side: .blue)
        drawCustomZones(ctx: &ctx, projection: projection, zones: customRed, side: .red)
        drawStampTiles(ctx: &ctx, projection: projection, tiles: stampTiles)
        drawOpenZones(ctx: &ctx, projection: projection, zones: openZones)
        drawOccupancy(ctx: &ctx, projection: projection, occupancy: occupancy)
        for item in squads where item.showPath {
            drawPath(ctx: &ctx, projection: projection, squad: item.squad, opacity: item.pathOpacity, draft: item.isDraft)
        }
        if !hideUnits {
            for item in squads.sorted(by: { $0.squad.deployZone.row < $1.squad.deployZone.row }) {
                drawSquadRings(ctx: &ctx, projection: projection, item: item)
            }
        }
        drawSeam(ctx: &ctx, projection: projection, arena: arena)
        if fogRedHalf {
            drawRedFog(ctx: &ctx, projection: projection, arena: arena)
        }
    }

    static func drawWallLayer(
        context: GraphicsContext,
        projection: ArenaProjection,
        arena: StitchedArena,
        squads: [SquadDraw],
        fadeOccludingWalls: Bool = true
    ) {
        var ctx = context
        drawWallShadows(ctx: &ctx, projection: projection, arena: arena)
        drawWalls(
            ctx: &ctx,
            projection: projection,
            arena: arena,
            squads: fadeOccludingWalls ? squads : []
        )
    }

    private static func drawSky(ctx: inout GraphicsContext, size: CGSize) {
        let sky = Gradient(colors: [
            Color(bbHex: 0x7ED0FF),
            Color(bbHex: 0x5CC3FF),
            Color(bbHex: 0x3A9BE0),
        ])
        ctx.fill(
            Path(CGRect(origin: .zero, size: size)),
            with: .linearGradient(sky, startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height))
        )
        let clouds: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (0.08, 0.04, 0.28, 0.055),
            (0.62, 0.03, 0.30, 0.06),
            (0.22, 0.10, 0.22, 0.045),
            (0.70, 0.11, 0.24, 0.045),
        ]
        for cloud in clouds {
            let rect = CGRect(
                x: cloud.0 * size.width,
                y: cloud.1 * size.height,
                width: cloud.2 * size.width,
                height: cloud.3 * size.height
            )
            ctx.fill(Path(ellipseIn: rect), with: .color(.white.opacity(0.72)))
        }
    }

    private static func drawOccupancy(
        ctx: inout GraphicsContext,
        projection: ArenaProjection,
        occupancy: [(col: Double, row: Double, side: ArenaSide)]
    ) {
        for mark in occupancy {
            let tileCol = floor(mark.col)
            let tileRow = floor(mark.row)
            let tl = pt(projection, tileCol, tileRow, 0.03)
            let tr = pt(projection, tileCol + 1, tileRow, 0.03)
            let br = pt(projection, tileCol + 1, tileRow + 1, 0.03)
            let bl = pt(projection, tileCol, tileRow + 1, 0.03)
            let fill = mark.side == .blue
                ? UIColor(red: 58 / 255, green: 168 / 255, blue: 1, alpha: 0.28)
                : UIColor(red: 1, green: 82 / 255, blue: 99 / 255, alpha: 0.28)
            fillPoly(ctx: &ctx, points: [tl, tr, br, bl], fill: fill, stroke: ArenaPalette.ink.withAlphaComponent(0.35), line: 1.2)
        }
    }

    private static func drawSouthCliff(ctx: inout GraphicsContext, projection: ArenaProjection, arena: StitchedArena) {
        // Portrait stitch: Blue occupies the near/south half, so the underside cliff is Blue stone.
        drawCliffBand(ctx: &ctx, projection: projection, cStart: -rim, cEnd: Double(arena.width) + rim, side: .blue)
    }

    private static func drawCliffBand(
        ctx: inout GraphicsContext,
        projection: ArenaProjection,
        cStart: Double,
        cEnd: Double,
        side: ArenaSide
    ) {
        let bottomRow = Double(projection.rows) + rim
        let segments = max(4, Int(((cEnd - cStart) * 0.75).rounded()))
        let step = (cEnd - cStart) / Double(segments)
        var topPts: [CGPoint] = []
        var midPts: [CGPoint] = []
        var botPts: [CGPoint] = []
        for i in 0...segments {
            let col = cStart + Double(i) * step
            let t = Double(i) / Double(segments)
            let arch = sin(t * .pi)
            let jagA = Double((i * 37 + (side == .blue ? 11 : 23)) % 5) * 0.08 - 0.14
            let jagB = Double((i * 53 + (side == .blue ? 7 : 19)) % 5) * 0.11 - 0.2
            let midDepth = -(1.05 + arch * 0.95 + jagA)
            let botDepth = -(1.85 + arch * 2.15 + jagB)
            topPts.append(pt(projection, col, bottomRow, 0.04))
            midPts.append(pt(projection, col + (t - 0.5) * -0.18, bottomRow + 0.06, midDepth))
            botPts.append(pt(projection, col + (t - 0.5) * -0.45, bottomRow + 0.12, botDepth))
        }
        fillPoly(ctx: &ctx, points: topPts + Array(botPts.reversed()), fill: ArenaPalette.cliffDeep(side), stroke: ArenaPalette.ink, line: 2.4)
        for i in 0..<segments {
            let fill = i % 3 == 0 ? ArenaPalette.cliffLight(side) : ArenaPalette.cliffMid(side)
            fillPoly(ctx: &ctx, points: [topPts[i], topPts[i + 1], midPts[i + 1], midPts[i]], fill: fill, stroke: ArenaPalette.ink, line: 1.2)
        }
        for i in 0..<segments {
            let fill = i % 2 == 0 ? ArenaPalette.cliffDark(side) : ArenaPalette.cliffDeep(side)
            fillPoly(ctx: &ctx, points: [midPts[i], midPts[i + 1], botPts[i + 1], botPts[i]], fill: fill, stroke: ArenaPalette.ink, line: 1.2)
        }
    }

    private static func drawPerimeter(ctx: inout GraphicsContext, projection: ArenaProjection, arena: StitchedArena) {
        let cols = arena.width
        let rows = arena.height
        let seam = arena.seamSplitRow
        drawCurb(ctx: &ctx, projection: projection, c0: -rim, c1: 0, r0: -rim, r1: 0, side: .red)
        for c in 0..<cols {
            let side: ArenaSide = .red
            drawCurb(ctx: &ctx, projection: projection, c0: Double(c), c1: Double(c + 1), r0: -rim, r1: 0, side: side)
        }
        drawCurb(ctx: &ctx, projection: projection, c0: Double(cols), c1: Double(cols) + rim, r0: -rim, r1: 0, side: .red)
        for r in 0..<rows {
            let side: ArenaSide = r < seam ? .red : .blue
            drawCurb(ctx: &ctx, projection: projection, c0: -rim, c1: 0, r0: Double(r), r1: Double(r + 1), side: side)
            drawCurb(ctx: &ctx, projection: projection, c0: Double(cols), c1: Double(cols) + rim, r0: Double(r), r1: Double(r + 1), side: side)
        }
    }

    private static func drawCurb(
        ctx: inout GraphicsContext,
        projection: ArenaProjection,
        c0: Double, c1: Double, r0: Double, r1: Double,
        side: ArenaSide
    ) {
        let tl = pt(projection, c0, r0, rimElev)
        let tr = pt(projection, c1, r0, rimElev)
        let br = pt(projection, c1, r1, rimElev)
        let bl = pt(projection, c0, r1, rimElev)
        let fbl = pt(projection, c0, r1, 0)
        let fbr = pt(projection, c1, r1, 0)
        fillPoly(ctx: &ctx, points: [bl, br, fbr, fbl], fill: ArenaPalette.rimFront(side), stroke: ArenaPalette.ink, line: 1.4)
        fillPoly(ctx: &ctx, points: [tl, tr, br, bl], fill: ArenaPalette.rimTop(side), stroke: ArenaPalette.ink, line: 1.4)
    }

    private static func drawPavers(ctx: inout GraphicsContext, projection: ArenaProjection, arena: StitchedArena) {
        for row in 0..<arena.height {
            for col in 0..<arena.width {
                let cell = arena.cells[row][col]
                let tl = pt(projection, Double(col), Double(row), 0)
                let tr = pt(projection, Double(col + 1), Double(row), 0)
                let br = pt(projection, Double(col + 1), Double(row + 1), 0)
                let bl = pt(projection, Double(col), Double(row + 1), 0)
                let hash = tileHash(col, row)
                let tone = hash % 3
                let fill: UIColor
                if cell.isConnectorGate {
                    fill = ArenaPalette.gatePad(cell.side)
                } else {
                    fill = ArenaPalette.ground(cell.side, tone: tone)
                }
                fillPoly(ctx: &ctx, points: [tl, tr, br, bl], fill: fill, stroke: ArenaPalette.mortar(cell.side), line: 1.1)

                var highlight = Path()
                highlight.move(to: lerp(tl, tr, 0.1).offset(dy: 1.2))
                highlight.addLine(to: lerp(tl, tr, 0.9).offset(dy: 1.2))
                ctx.stroke(highlight, with: .color(.arena(ArenaPalette.groundHighlight(cell.side))), lineWidth: 1.4)

                if cell.isConnectorGate {
                    let cx = (tl.x + tr.x + br.x + bl.x) * 0.25
                    let cy = (tl.y + tr.y + br.y + bl.y) * 0.25
                    let rx = abs(br.x - bl.x) * 0.3
                    let ry = abs(bl.y - tl.y) * 0.3
                    var chevron = Path()
                    if cell.side == .blue {
                        chevron.move(to: CGPoint(x: cx - rx * 0.34, y: cy - ry * 0.48))
                        chevron.addLine(to: CGPoint(x: cx + rx * 0.36, y: cy))
                        chevron.addLine(to: CGPoint(x: cx - rx * 0.34, y: cy + ry * 0.48))
                    } else {
                        chevron.move(to: CGPoint(x: cx + rx * 0.34, y: cy - ry * 0.48))
                        chevron.addLine(to: CGPoint(x: cx - rx * 0.36, y: cy))
                        chevron.addLine(to: CGPoint(x: cx + rx * 0.34, y: cy + ry * 0.48))
                    }
                    ctx.stroke(chevron, with: .color(.arena(ArenaPalette.gateChevron(cell.side))), style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                }

                if cell.isDeployZone {
                    let cx = (tl.x + tr.x + br.x + bl.x) * 0.25
                    let cy = (tl.y + tr.y + br.y + bl.y) * 0.25
                    let rx = max(4, abs(br.x - bl.x) * 0.28)
                    let ry = max(2.6, abs(bl.y - tl.y) * 0.28)
                    ctx.stroke(
                        Path(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2)),
                        with: .color(.white),
                        lineWidth: 2.2
                    )
                }
            }
        }
    }

    private static func drawCustomZones(ctx: inout GraphicsContext, projection: ArenaProjection, zones: [GridCoord], side: ArenaSide) {
        for zone in zones {
            let center = pt(projection, Double(zone.col) + 0.5, Double(zone.row) + 0.5, 0.02)
            let depth = projection.perspectiveScale(atRow: Double(zone.row) + 0.5)
            let rx = 24 * depth
            let ry = 13 * depth
            ctx.stroke(
                Path(ellipseIn: CGRect(x: center.x - rx, y: center.y - ry, width: rx * 2, height: ry * 2)),
                with: .color(Color(bbHex: 0xFFE678)),
                lineWidth: 3
            )
            _ = side
        }
    }

    private static func drawStampTiles(ctx: inout GraphicsContext, projection: ArenaProjection, tiles: [GridCoord]) {
        for tile in tiles {
            let center = pt(projection, Double(tile.col) + 0.5, Double(tile.row) + 0.5, 0.03)
            let depth = projection.perspectiveScale(atRow: Double(tile.row) + 0.5)
            let rx = 22 * depth
            let ry = 12 * depth
            ctx.fill(
                Path(ellipseIn: CGRect(x: center.x - rx, y: center.y - ry, width: rx * 2, height: ry * 2)),
                with: .color(Color(red: 114 / 255, green: 240 / 255, blue: 152 / 255, opacity: 0.28))
            )
        }
    }

    private static func drawOpenZones(ctx: inout GraphicsContext, projection: ArenaProjection, zones: [GridCoord]) {
        for zone in zones {
            let center = pt(projection, Double(zone.col) + 0.5, Double(zone.row) + 0.5, 0.03)
            let depth = projection.perspectiveScale(atRow: Double(zone.row) + 0.5)
            let rx = 28 * depth
            let ry = 15 * depth
            ctx.stroke(
                Path(ellipseIn: CGRect(x: center.x - rx, y: center.y - ry, width: rx * 2, height: ry * 2)),
                with: .color(Color(bbHex: 0xFFE978)),
                lineWidth: 2.4
            )
        }
    }

    private static func drawWallShadows(ctx: inout GraphicsContext, projection: ArenaProjection, arena: StitchedArena) {
        for row in 0..<arena.height {
            for col in 0..<arena.width {
                let cell = arena.cells[row][col]
                guard cell.kind == .wall else { continue }
                let hasS = isWall(arena, col, row + 1, cell.side)
                let hasE = isWall(arena, col + 1, row, cell.side)
                if !hasS {
                    let p0 = pt(projection, Double(col) + 0.08, Double(row + 1), 0)
                    let p1 = pt(projection, Double(col + 1) + (hasE ? 0 : 0.28), Double(row + 1), 0)
                    let p2 = pt(projection, Double(col + 1) + (hasE ? 0.04 : 0.28), min(Double(arena.height), Double(row + 1) + 0.22), 0)
                    let p3 = pt(projection, Double(col) + 0.18, min(Double(arena.height), Double(row + 1) + 0.22), 0)
                    fillPoly(ctx: &ctx, points: [p0, p1, p2, p3], fill: ArenaPalette.wallShadow(cell.side), stroke: nil, line: 0)
                }
            }
        }
    }

    private static func drawWalls(
        ctx: inout GraphicsContext,
        projection: ArenaProjection,
        arena: StitchedArena,
        squads: [SquadDraw]
    ) {
        var cutaway = Set<String>()
        for item in squads {
            let r = item.squad.deployZone.row + 1
            let c = item.squad.deployZone.col
            if r < arena.height, arena.cells[r][c].kind == .wall {
                cutaway.insert("\(c),\(r)")
            }
        }
        for row in 0..<arena.height {
            for col in 0..<arena.width {
                let cell = arena.cells[row][col]
                guard cell.kind == .wall else { continue }
                let faded = cutaway.contains("\(col),\(row)")
                drawWall(ctx: &ctx, projection: projection, arena: arena, cell: cell, faded: faded)
            }
        }
    }

    private static func drawWall(
        ctx: inout GraphicsContext,
        projection: ArenaProjection,
        arena: StitchedArena,
        cell: StitchedCell,
        faded: Bool
    ) {
        let col = cell.col
        let row = cell.row
        let hasN = isWall(arena, col, row - 1, cell.side)
        let hasS = isWall(arena, col, row + 1, cell.side)
        let hasW = isWall(arena, col - 1, row, cell.side)
        let hasE = isWall(arena, col + 1, row, cell.side)
        let tl = pt(projection, Double(col), Double(row), wallElev)
        let tr = pt(projection, Double(col + 1), Double(row), wallElev)
        let br = pt(projection, Double(col + 1), Double(row + 1), wallElev)
        let bl = pt(projection, Double(col), Double(row + 1), wallElev)
        let btr = pt(projection, Double(col + 1), Double(row), 0)
        let bbr = pt(projection, Double(col + 1), Double(row + 1), 0)
        let bbl = pt(projection, Double(col), Double(row + 1), 0)
        let btl = pt(projection, Double(col), Double(row), 0)
        let alpha: CGFloat = faded ? 0.35 : 1
        let centerCol = Double(col) + 0.5
        if centerCol < Double(arena.width) * 0.5 - 0.08, !hasE {
            fillPoly(ctx: &ctx, points: [tr, br, bbr, btr], fill: ArenaPalette.wallSide(cell.side).withAlphaComponent(alpha), stroke: ArenaPalette.ink.withAlphaComponent(alpha), line: 1.6)
        }
        if centerCol > Double(arena.width) * 0.5 + 0.08, !hasW {
            fillPoly(ctx: &ctx, points: [tl, bl, bbl, btl], fill: ArenaPalette.wallSide(cell.side).withAlphaComponent(alpha), stroke: ArenaPalette.ink.withAlphaComponent(alpha), line: 1.6)
        }
        if !hasS {
            fillPoly(ctx: &ctx, points: [bl, br, bbr, bbl], fill: ArenaPalette.wallFront(cell.side).withAlphaComponent(alpha), stroke: ArenaPalette.ink.withAlphaComponent(alpha), line: 1.8)
            var course = Path()
            let c1l = pt(projection, Double(col), Double(row + 1), wallElev * 0.34)
            let c1r = pt(projection, Double(col + 1), Double(row + 1), wallElev * 0.34)
            course.move(to: c1l)
            course.addLine(to: c1r)
            ctx.stroke(course, with: .color(.arena(ArenaPalette.wallMortar(cell.side).withAlphaComponent(alpha))), lineWidth: 1.1)
        }
        fillPoly(ctx: &ctx, points: [tl, tr, br, bl], fill: ArenaPalette.wallTop(cell.side).withAlphaComponent(alpha), stroke: nil, line: 0)
        strokeEdge(ctx: &ctx, a: tl, b: tr, ink: !hasN, mortar: ArenaPalette.wallMortar(cell.side), alpha: alpha)
        strokeEdge(ctx: &ctx, a: bl, b: br, ink: !hasS, mortar: ArenaPalette.wallMortar(cell.side), alpha: alpha)
        strokeEdge(ctx: &ctx, a: tl, b: bl, ink: !hasW, mortar: ArenaPalette.wallMortar(cell.side), alpha: alpha)
        strokeEdge(ctx: &ctx, a: tr, b: br, ink: !hasE, mortar: ArenaPalette.wallMortar(cell.side), alpha: alpha)
    }

    private static func drawPath(
        ctx: inout GraphicsContext,
        projection: ArenaProjection,
        squad: DeployedSquad,
        opacity: CGFloat,
        draft: Bool
    ) {
        let points = squad.routedPath.isEmpty ? squad.waypoints : squad.routedPath
        guard points.count >= 2 else { return }
        var path = Path()
        let first = pt(projection, points[0].col, points[0].row, 0.06)
        path.move(to: first)
        for point in points.dropFirst() {
            path.addLine(to: pt(projection, point.col, point.row, 0.06))
        }
        let casing = squad.side == .blue ? ArenaPalette.bluePathCasing : ArenaPalette.redPathCasing
        let stroke = draft ? ArenaPalette.draftPath : (squad.side == .blue ? ArenaPalette.bluePath : ArenaPalette.redPath)
        ctx.stroke(path, with: .color(.arena(casing).opacity(opacity)), style: StrokeStyle(lineWidth: 8.5, lineCap: .round, lineJoin: .round))
        ctx.stroke(path, with: .color(.arena(stroke).opacity(min(1, opacity + 0.08))), style: StrokeStyle(lineWidth: 4.2, lineCap: .round, lineJoin: .round, dash: [8, 5]))
        if let last = points.last, let prev = points.dropLast().last {
            let tip = pt(projection, last.col, last.row, 0.08)
            let before = pt(projection, prev.col, prev.row, 0.08)
            let angle = atan2(tip.y - before.y, tip.x - before.x)
            var arrow = Path()
            arrow.move(to: tip)
            arrow.addLine(to: CGPoint(x: tip.x - 12 * cos(angle - 0.45), y: tip.y - 12 * sin(angle - 0.45)))
            arrow.addLine(to: CGPoint(x: tip.x - 12 * cos(angle + 0.45), y: tip.y - 12 * sin(angle + 0.45)))
            arrow.closeSubpath()
            ctx.fill(arrow, with: .color(.arena(stroke).opacity(opacity)))
        }
    }

    private static func drawSquadRings(ctx: inout GraphicsContext, projection: ArenaProjection, item: SquadDraw) {
        let zone = item.squad.deployZone
        let center = pt(projection, Double(zone.col) + 0.5, Double(zone.row) + 0.5, 0.04)
        let depth = projection.perspectiveScale(atRow: Double(zone.row) + 0.5)
        let rx = (item.squad.tier == .three ? 34 : item.squad.tier == .two ? 30 : 25) * depth
        let ry = (item.squad.tier == .three ? 18 : item.squad.tier == .two ? 16 : 13.5) * depth
        ctx.fill(
            Path(ellipseIn: CGRect(x: center.x - 27 * depth, y: center.y - 14.5 * depth + 3, width: 54 * depth, height: 29 * depth)),
            with: .color(Color(red: 36 / 255, green: 20 / 255, blue: 12 / 255, opacity: 0.28))
        )
        let fill = item.squad.side == .blue
            ? Color(red: 58 / 255, green: 168 / 255, blue: 1, opacity: 0.24)
            : Color(red: 1, green: 82 / 255, blue: 99 / 255, opacity: 0.24)
        ctx.fill(Path(ellipseIn: CGRect(x: center.x - rx, y: center.y - ry, width: rx * 2, height: ry * 2)), with: .color(fill))
        ctx.stroke(
            Path(ellipseIn: CGRect(x: center.x - rx, y: center.y - ry, width: rx * 2, height: ry * 2)),
            with: .color(.arena(ArenaPalette.ink)),
            lineWidth: 3.2
        )
        let ring = item.isDraft || item.highlighted ? Color(bbHex: 0xFFE566) : .arena(ArenaPalette.teamRing(item.squad.side))
        ctx.stroke(
            Path(ellipseIn: CGRect(x: center.x - rx, y: center.y - ry, width: rx * 2, height: ry * 2)),
            with: .color(ring),
            lineWidth: 2.4
        )
    }

    private static func drawRedFog(ctx: inout GraphicsContext, projection: ArenaProjection, arena: StitchedArena) {
        let tl = pt(projection, 0, 0, 0.2)
        let tr = pt(projection, Double(arena.width), 0, 0.2)
        let br = pt(projection, Double(arena.width), Double(arena.seamSplitRow), 0.2)
        let bl = pt(projection, 0, Double(arena.seamSplitRow), 0.2)
        fillPoly(
            ctx: &ctx,
            points: [tl, tr, br, bl],
            fill: UIColor(red: 18 / 255, green: 28 / 255, blue: 48 / 255, alpha: 0.58),
            stroke: ArenaPalette.ink.withAlphaComponent(0.35),
            line: 1.6
        )
        let mid = pt(projection, Double(arena.width) * 0.5, Double(arena.seamSplitRow) * 0.48, 0.4)
        let label = Text("RIVAL SIDE HIDDEN")
            .font(.bbDisplay(11))
            .foregroundColor(.white)
        ctx.draw(label, at: mid, anchor: .center)
    }

    private static func drawSeam(ctx: inout GraphicsContext, projection: ArenaProjection, arena: StitchedArena) {
        let row = Double(arena.seamSplitRow)
        var seam = Path()
        seam.move(to: pt(projection, 0, row, 0.08))
        seam.addLine(to: pt(projection, Double(arena.width), row, 0.08))
        ctx.stroke(seam, with: .color(.arena(ArenaPalette.ink).opacity(0.35)), style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
    }

    static func formation(unitCount: Int) -> [(dc: Double, dr: Double, size: CGFloat)] {
        if unitCount <= 1 { return [(0, 0.04, 62)] }
        if unitCount == 2 { return [(-0.2, -0.08, 50), (0.2, 0.12, 52)] }
        if unitCount <= 3 { return [(-0.24, -0.14, 42), (0.24, -0.1, 42), (0, 0.16, 45)] }
        return [(-0.28, -0.18, 33), (0.24, -0.18, 33), (0, -0.02, 35), (-0.22, 0.18, 34), (0.22, 0.18, 34)]
    }

    static func pt(_ projection: ArenaProjection, _ col: Double, _ row: Double, _ elev: Double) -> CGPoint {
        let p = projection.project(col: col, row: row, elev: elev)
        return CGPoint(x: p.x, y: p.y)
    }

    private static func isWall(_ arena: StitchedArena, _ col: Int, _ row: Int, _ side: ArenaSide) -> Bool {
        guard row >= 0, row < arena.height, col >= 0, col < arena.width else { return false }
        let cell = arena.cells[row][col]
        return cell.kind == .wall && cell.side == side
    }

    private static func tileHash(_ col: Int, _ row: Int) -> Int {
        Int(UInt32(truncatingIfNeeded: (col &* 73856093) ^ (row &* 19349663)))
    }

    private static func lerp(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
        CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
    }

    private static func fillPoly(ctx: inout GraphicsContext, points: [CGPoint], fill: UIColor, stroke: UIColor?, line: CGFloat) {
        guard points.count >= 3 else { return }
        var path = Path()
        path.move(to: points[0])
        for point in points.dropFirst() { path.addLine(to: point) }
        path.closeSubpath()
        ctx.fill(path, with: .color(.arena(fill)))
        if let stroke, line > 0 {
            ctx.stroke(path, with: .color(.arena(stroke)), lineWidth: line)
        }
    }

    private static func strokeEdge(ctx: inout GraphicsContext, a: CGPoint, b: CGPoint, ink: Bool, mortar: UIColor, alpha: CGFloat) {
        var path = Path()
        path.move(to: a)
        path.addLine(to: b)
        if ink {
            ctx.stroke(path, with: .color(.arena(ArenaPalette.ink).opacity(alpha)), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
        } else {
            ctx.stroke(path, with: .color(.arena(mortar).opacity(0.45 * alpha)), lineWidth: 1)
        }
    }
}

private extension CGPoint {
    func offset(dy: CGFloat) -> CGPoint { CGPoint(x: x, y: y + dy) }
}
