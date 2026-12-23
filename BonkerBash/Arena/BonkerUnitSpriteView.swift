import SwiftUI

/// Full-size Bonker PNG rig matching web `BonkerUnitSprite`: facing, idle bob, team ring, HP bar.
struct BonkerUnitSpriteView: View {
    var bonkerId: BonkerId
    var side: ArenaSide
    var facing: FacingDirection
    var state: BonkerAnimState = .idle
    var size: CGFloat
    var showHpBar: Bool = false
    var hp: Double = 100
    var maxHp: Double = 100
    var showGroundRing: Bool = true
    var hitFlash: Bool = false
    var reducedMotion: Bool = false
    var animateIdle: Bool = true

    var body: some View {
        let profile = BonkerAnimations.profile(for: bonkerId)
        let hpPct = max(0, min(1, hp / max(1, maxHp)))
        let motionOff = reducedMotion || !animateIdle
        TimelineView(.animation(minimumInterval: motionOff ? 1 : 1 / 20, paused: motionOff)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let bob = motionOff ? 0 : sin(t * 2.4 + Double(bonkerId.hashValue % 7)) * size * 0.03
            let squash = motionOff ? 1 : 1 + sin(t * 2.4) * 0.03
            ZStack(alignment: .bottom) {
                Ellipse()
                    .fill(Color(red: 24 / 255, green: 16 / 255, blue: 10 / 255, opacity: 0.42))
                    .frame(width: size * 0.70, height: size * 0.20)
                    .offset(y: size * 0.04)
                if showGroundRing {
                    Ellipse()
                        .stroke(teamRing, lineWidth: max(2, size * 0.045))
                        .background(
                            Ellipse().fill(teamGlow.opacity(0.22))
                        )
                        .frame(width: size * 0.78, height: size * 0.22)
                }

                Image(uiImage: BonkerSpriteArt.image(for: bonkerId))
                    .resizable()
                    .scaledToFit()
                    .frame(width: size * 0.92, height: size * 0.92)
                    .scaleEffect(x: facing == .right ? 1 : -1, y: 1)
                    .scaleEffect(x: state == .attack ? 1.06 : squash, y: state == .attack ? 0.94 : 2 - squash, anchor: .bottom)
                    .offset(y: -bob + CGFloat(profile.groundOffsetPct) * size * 0.002)
                    .shadow(color: teamGlow.opacity(0.45), radius: size * 0.05)
                    .brightness(hitFlash ? 0.35 : 0)
                    .opacity(state == .ko ? 0.35 : 1)

                if showHpBar {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color(bbHex: 0x1A222C))
                            Capsule()
                                .fill(teamBar)
                                .frame(width: max(2, geo.size.width * hpPct))
                        }
                        .overlay(Capsule().stroke(Color.bbEspressoInk, lineWidth: 1.4))
                    }
                    .frame(width: size * 0.62, height: max(5, size * 0.09))
                    .offset(y: -size * 0.92)
                }
            }
            .frame(width: size, height: size)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var teamRing: Color {
        side == .blue ? Color(bbHex: 0x3B9BFF) : Color(bbHex: 0xFF5263)
    }

    private var teamGlow: Color {
        side == .blue ? Color(bbHex: 0x1E78FF) : Color(bbHex: 0xE53935)
    }

    private var teamBar: Color {
        side == .blue ? Color(bbHex: 0x3B82F6) : Color(bbHex: 0xEF4444)
    }
}

enum CartoonArenaUnits {
    /// Portrait occupancy: web combat sizes scaled to the local tile, then lifted so
    /// units read as full character rigs rather than tiny stickers.
    static func combatSize(
        bonkerId: BonkerId,
        visualScale: Double,
        tileSize: CGFloat,
        depth: CGFloat
    ) -> CGFloat {
        let role = BonkerSpriteArt.spriteHeight(for: bonkerId)
        return max(28, tileSize * 1.18 * role * CGFloat(visualScale) * depth)
    }

    static func deploySize(formationSize: CGFloat, tileSize: CGFloat, depth: CGFloat, visualScale: Double) -> CGFloat {
        max(26, tileSize * (formationSize / 52) * 1.05 * depth * CGFloat(visualScale))
    }
}
