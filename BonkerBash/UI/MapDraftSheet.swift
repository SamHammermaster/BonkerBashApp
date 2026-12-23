import SwiftUI

struct MapDraftSheet: View {
    @ObservedObject var flow: PlayNowFlow
    var onBackHome: () -> Void

    var body: some View {
        ZStack {
            StorybookMatchBackdrop()

            VStack(spacing: 10) {
                HStack {
                    Button("HOME", action: onBackHome)
                        .buttonStyle(MatchChromeButtonStyle())
                    Spacer()
                    Text("1 OF 3")
                        .font(.bbDisplay(13))
                        .foregroundStyle(Color.bbEspressoInk)
                        .padding(.horizontal, 10)
                        .frame(minHeight: 32)
                        .background(Color.bbGold)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Color.bbEspressoInk, lineWidth: 2))
                }

                Text("PICK YOUR ARENA")
                    .font(.bbDisplay(24))
                    .foregroundStyle(Color.bbEspressoInk)
                    .shadow(color: .white.opacity(0.55), radius: 0, y: 1)

                if flow.blueHalfOptions.indices.contains(flow.previewBlueIndex) {
                    let half = flow.blueHalfOptions[flow.previewBlueIndex]
                    VStack(spacing: 6) {
                        Text(half.displayName.uppercased())
                            .font(.bbDisplay(18))
                            .foregroundStyle(Color.bbGoldHi)
                        Text("\(MapConstants.halfOpennessLabels[half.openness] ?? half.openness.rawValue)  ·  \(half.tagline)")
                            .font(.bbUI(12, weight: .semibold))
                            .foregroundStyle(Color.bbText)
                            .multilineTextAlignment(.center)
                        CartoonArenaPreview(arena: MapDraft.previewArena(blueHalf: half), fogRedHalf: true)
                            .frame(maxWidth: .infinity)
                            .frame(height: 280)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .padding(10)
                    .background(Color.bbNavyDeep.opacity(0.88))
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color.bbGold, lineWidth: 3)
                    )
                }

                HStack(spacing: 8) {
                    ForEach(Array(flow.blueHalfOptions.enumerated()), id: \.offset) { index, half in
                        Button {
                            GameAudio.shared.play(.pop)
                            flow.previewBlueHalf(index)
                        } label: {
                            VStack(spacing: 4) {
                                Text("\(index + 1)")
                                    .font(.bbDisplay(12))
                                Text(half.displayName)
                                    .font(.bbUI(10, weight: .bold))
                                    .lineLimit(2)
                                    .multilineTextAlignment(.center)
                                Text(MapConstants.halfOpennessLabels[half.openness] ?? "")
                                    .font(.bbUI(10, weight: .medium))
                            }
                            .foregroundStyle(flow.previewBlueIndex == index ? Color.bbEspressoInk : Color.bbText)
                            .padding(8)
                            .frame(maxWidth: .infinity, minHeight: 84)
                            .background(flow.previewBlueIndex == index ? Color.bbGold : Color.bbNavyDeep)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(flow.previewBlueIndex == index ? Color.bbEspressoInk : Color.bbGold.opacity(0.45), lineWidth: 2)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("mapHalf-\(index)")
                    }
                }

                Text("Your half is live. Rival side stays hidden until lock-in.")
                    .font(.bbUI(12, weight: .semibold))
                    .foregroundStyle(Color.bbEspressoInk)

                Spacer(minLength: 4)

                Button {
                    GameAudio.shared.play(.seamLock)
                    flow.lockArena()
                } label: {
                    Text("LOCK IN ARENA")
                }
                .buttonStyle(
                    ChunkyButtonStyle(
                        fillHi: .bbGoldHi,
                        fill: .bbGold,
                        fillDeep: .bbGoldDeep,
                        lip: .bbGoldLip,
                        foreground: Color.white
                    )
                )
                .accessibilityIdentifier("lockArenaButton")
            }
            .padding(BBMetrics.screenPadding)
        }
    }
}
