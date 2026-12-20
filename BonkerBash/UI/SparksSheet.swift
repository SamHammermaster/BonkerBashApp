import SwiftUI

struct SparksSheet: View {
    var profile: PlayerProfile
    var onClose: () -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                HomeSkyBackdrop()
                VStack(spacing: 16) {
                    StorybookPanel {
                        VStack(spacing: 8) {
                            Image(systemName: "sparkle")
                                .font(.system(size: 28, weight: .bold))
                                .foregroundStyle(Color.bbBlue)
                            Text("BALANCE")
                                .font(.bbDisplay(12))
                                .foregroundStyle(Color.bbEspressoInkSoft)
                            Text("\(profile.sparks) / \(profile.sparksCap)")
                                .font(.bbDisplay(28))
                                .foregroundStyle(Color.bbEspressoInk)
                            Text("Earn Sparks from every match. Upgrades stay off in this v1 build.")
                                .font(.bbUI(13, weight: .medium))
                                .foregroundStyle(Color.bbEspressoInkSoft)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    Spacer()
                    Button("DONE", action: onClose)
                        .buttonStyle(
                            ChunkyButtonStyle(
                                fillHi: .bbBlueHi,
                                fill: .bbBlue,
                                fillDeep: .bbBlueDeep,
                                lip: .bbBlueLip
                            )
                        )
                }
                .padding(BBMetrics.screenPadding)
            }
            .navigationTitle("Sparks")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", action: onClose)
                        .foregroundStyle(Color.bbText)
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
        }
        .accessibilityIdentifier("sparksSheet")
    }
}
