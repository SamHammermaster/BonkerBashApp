import SwiftUI

struct HomeView: View {
    var onPlay: () -> Void

    private let roster = ["Grumple", "Plonker", "Pricklet", "Splort", "Bonklet"]

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [.bbNavyDeep, .bbNavy, .bbNavyHi],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 16) {
                BundleImage.image(named: "bonkerbashtitle")
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 140)
                    .padding(.top, 8)
                    .accessibilityLabel("Bonker Bash")

                BundleImage.image(named: "bonkerbashisland")
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: BBMetrics.cardRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: BBMetrics.cardRadius, style: .continuous)
                            .stroke(Color.bbEspressoInk, lineWidth: 3)
                    )
                    .accessibilityLabel("Storybook island arena")

                HStack(spacing: 8) {
                    ForEach(roster, id: \.self) { name in
                        BundleImage.image(named: name)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity)
                            .accessibilityLabel(name)
                    }
                }
                .padding(.horizontal, 4)

                Spacer(minLength: 8)

                Button(action: onPlay) {
                    Text("PLAY NOW")
                        .font(.bbDisplay(20))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: BBMetrics.minTouch + 8)
                        .background(
                            LinearGradient(
                                colors: [.bbEmeraldHi, .bbEmerald, .bbEmeraldDeep],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: BBMetrics.controlRadius, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: BBMetrics.controlRadius, style: .continuous)
                                .stroke(Color.bbEspressoInk, lineWidth: 2.5)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("playNowButton")

                Text("Draft your squad. Bonk the arena.")
                    .font(.bbUI(13, weight: .medium))
                    .foregroundStyle(Color.bbTextMuted)
                    .multilineTextAlignment(.center)
            }
            .padding(BBMetrics.screenPadding)
        }
        .toolbar(.hidden, for: .navigationBar)
    }
}

#Preview {
    HomeView(onPlay: {})
}
