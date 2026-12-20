import SwiftUI

/// Home hero: floating 3/4 island with volumetric Bonker toys standing on the tilted floor.
struct HomeDioramaView: View {
    var squad: [BonkerId]
    var reducedMotion: Bool
    var onInspect: (BonkerId) -> Void

    @State private var islandBob = false
    @State private var unitBob = false

    private var featured: [BonkerId] {
        Array(squad.prefix(3))
    }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = width * (756.0 / 1344.0)

            ZStack(alignment: .bottom) {
                Ellipse()
                    .fill(Color.bbEspressoInk.opacity(0.28))
                    .frame(width: width * 0.72, height: height * 0.16)
                    .blur(radius: 10)
                    .offset(y: height * 0.08)

                BundleImage.image(named: "bonkerbashisland")
                    .resizable()
                    .scaledToFit()
                    .frame(width: width, height: height)
                    .shadow(color: Color.black.opacity(0.28), radius: 16, y: 14)

                ForEach(Array(featured.enumerated()), id: \.offset) { index, id in
                    dioramaBonker(
                        id: id,
                        slot: slot(for: index, count: featured.count),
                        islandSize: CGSize(width: width, height: height)
                    )
                }
            }
            .frame(width: width, height: height + 18)
            .offset(y: islandBob ? -7 : 0)
        }
        .aspectRatio(1344.0 / 790.0, contentMode: .fit)
        .onAppear { startMotion() }
        .onChange(of: reducedMotion) { _, _ in startMotion() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Storybook island arena")
    }

    private func dioramaBonker(id: BonkerId, slot: DioramaSlot, islandSize: CGSize) -> some View {
        let definition = BonkerRoster.definition(for: id)
        let figureHeight = islandSize.height * slot.heightFactor
        let figureWidth = figureHeight * 0.92

        return Button {
            onInspect(id)
        } label: {
            ZStack(alignment: .bottom) {
                Ellipse()
                    .fill(Color.bbEspressoInk.opacity(0.38))
                    .frame(width: figureWidth * 0.62, height: figureHeight * 0.13)
                    .blur(radius: 1.2)
                    .offset(y: 3)

                BundleImage.image(named: definition.name)
                    .resizable()
                    .scaledToFit()
                    .frame(width: figureWidth, height: figureHeight)
                    .scaleEffect(x: slot.facing, y: 1)
                    .shadow(color: Color.black.opacity(0.28), radius: 5, y: 4)
                    .offset(y: unitBob ? -figureHeight * 0.035 : 0)
                    .scaleEffect(x: unitBob ? 0.985 : 1, y: unitBob ? 1.02 : 1, anchor: .bottom)
            }
            .frame(width: figureWidth, height: figureHeight + 8, alignment: .bottom)
        }
        .buttonStyle(.plain)
        .position(
            x: islandSize.width * slot.x,
            y: islandSize.height * slot.feetY - figureHeight * 0.48
        )
        .zIndex(slot.z)
        .accessibilityLabel(definition.name)
    }

    private func slot(for index: Int, count: Int) -> DioramaSlot {
        // Camera looks up the island: nearer units sit lower and larger.
        if count == 1 {
            return DioramaSlot(x: 0.50, feetY: 0.66, heightFactor: 0.50, facing: 1, z: 3)
        }
        switch index {
        case 0:
            return DioramaSlot(x: 0.31, feetY: 0.60, heightFactor: 0.42, facing: 1, z: 1)
        case 1:
            return DioramaSlot(x: 0.50, feetY: 0.68, heightFactor: 0.52, facing: 1, z: 3)
        default:
            return DioramaSlot(x: 0.69, feetY: 0.60, heightFactor: 0.42, facing: -1, z: 2)
        }
    }

    private func startMotion() {
        islandBob = false
        unitBob = false
        guard !reducedMotion else { return }
        withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) {
            islandBob = true
        }
        withAnimation(.easeInOut(duration: 1.45).repeatForever(autoreverses: true)) {
            unitBob = true
        }
    }
}

private struct DioramaSlot {
    var x: CGFloat
    var feetY: CGFloat
    var heightFactor: CGFloat
    var facing: CGFloat
    var z: Double
}
