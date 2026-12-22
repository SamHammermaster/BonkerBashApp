import SwiftUI

struct StorybookPanel<Content: View>: View {
    var fill: Color = .bbParchment
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(16)
            .background(fill)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Color.bbEspressoInk, lineWidth: 3)
            )
            .shadow(color: Color.bbEspressoInk.opacity(0.28), radius: 0, y: 4)
    }
}

struct ChunkyButtonStyle: ButtonStyle {
    var fillHi: Color
    var fill: Color
    var fillDeep: Color
    var lip: Color
    var foreground: Color = .white

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.bbDisplay(22))
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity)
            .frame(minHeight: BBMetrics.minTouch + 12)
            .background(
                LinearGradient(colors: [fillHi, fill, fillDeep], startPoint: .top, endPoint: .bottom)
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.bbEspressoInk, lineWidth: 3)
            )
            .shadow(color: lip, radius: 0, y: configuration.isPressed ? 1 : 5)
            .offset(y: configuration.isPressed ? 3 : 0)
    }
}

struct HomeStatPill: View {
    var icon: String
    var value: String
    var tint: Color

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(tint)
            Text(value)
                .font(.bbUI(14, weight: .bold))
                .foregroundStyle(Color.bbText)
                .monospacedDigit()
        }
        .padding(.horizontal, 10)
        .frame(minHeight: 32)
        .background(Color.bbHomePill.opacity(0.92))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color.bbEspressoInk, lineWidth: 2))
    }
}

struct HomeIconButton: View {
    var systemName: String
    var label: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Color.bbEspressoInk)
                .frame(width: BBMetrics.minTouch, height: BBMetrics.minTouch)
                .background(Color.bbParchment)
                .clipShape(Circle())
                .overlay(Circle().stroke(Color.bbEspressoInk, lineWidth: 2.5))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

struct BonkerPortrait: View {
    var id: BonkerId
    var size: CGFloat = 64
    var selected: Bool = false

    var body: some View {
        let definition = BonkerRoster.definition(for: id)
        BundleImage.image(named: definition.name)
            .resizable()
            .scaledToFit()
            .padding(6)
            .frame(width: size, height: size)
            .background(
                LinearGradient(
                    colors: [
                        Color(bbHexString: definition.cardBgTop),
                        Color(bbHexString: definition.cardBgBottom),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .clipShape(Circle())
            .overlay(
                Circle().stroke(selected ? Color.bbGold : Color.bbEspressoInk, lineWidth: selected ? 3.5 : 2.5)
            )
            .shadow(color: Color.bbEspressoInk.opacity(0.25), radius: 0, y: 2)
            .accessibilityLabel(definition.name)
    }
}

struct StorybookMatchBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(bbHex: 0x7ED0FF), Color.bbSkyTop, Color(bbHex: 0x3A9BE0)],
                startPoint: .top,
                endPoint: .bottom
            )
            Canvas { context, size in
                let clouds: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
                    (0.08, 0.10, 0.28, 0.07),
                    (0.62, 0.07, 0.30, 0.08),
                    (0.22, 0.18, 0.22, 0.06),
                    (0.70, 0.20, 0.24, 0.06),
                ]
                for cloud in clouds {
                    let rect = CGRect(
                        x: cloud.0 * size.width,
                        y: cloud.1 * size.height,
                        width: cloud.2 * size.width,
                        height: cloud.3 * size.height
                    )
                    context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(0.72)))
                }
            }
            .allowsHitTesting(false)
        }
        .ignoresSafeArea()
    }
}

struct HomeSkyBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [.bbHomeSkyHi, .bbHomeSky, .bbHomeSkyDeep],
                startPoint: .top,
                endPoint: .bottom
            )
            Canvas { context, size in
                let stars: [(CGFloat, CGFloat, CGFloat)] = [
                    (0.12, 0.08, 2.2), (0.28, 0.14, 1.6), (0.46, 0.06, 2.4),
                    (0.71, 0.11, 1.8), (0.88, 0.07, 2.0), (0.18, 0.22, 1.4),
                    (0.62, 0.19, 1.7), (0.81, 0.24, 1.5), (0.08, 0.36, 1.3),
                    (0.93, 0.33, 1.9), (0.35, 0.31, 1.2), (0.54, 0.27, 1.6),
                ]
                for star in stars {
                    let rect = CGRect(
                        x: star.0 * size.width,
                        y: star.1 * size.height,
                        width: star.2,
                        height: star.2
                    )
                    context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(0.85)))
                }
            }
            .allowsHitTesting(false)
        }
        .ignoresSafeArea()
    }
}
