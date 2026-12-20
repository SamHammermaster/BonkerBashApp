import SwiftUI

struct MapDraftSheet: View {
    @ObservedObject var flow: PlayNowFlow
    var onBackHome: () -> Void

    var body: some View {
        ZStack {
            LinearGradient(colors: [.bbNavyDeep, .bbNavy, .bbNavyHi], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            VStack(spacing: 12) {
                HStack {
                    Button("HOME", action: onBackHome)
                        .buttonStyle(MatchChromeButtonStyle())
                    Spacer()
                    Text("1 OF 3")
                        .font(.bbDisplay(13))
                        .foregroundStyle(Color.bbGoldHi)
                }

                Text("PICK YOUR ARENA")
                    .font(.bbDisplay(22))
                    .foregroundStyle(Color.bbText)

                if flow.blueHalfOptions.indices.contains(flow.previewBlueIndex) {
                    let half = flow.blueHalfOptions[flow.previewBlueIndex]
                    VStack(spacing: 6) {
                        Text(half.displayName.uppercased())
                            .font(.bbDisplay(16))
                            .foregroundStyle(Color.bbText)
                        Text("\(MapConstants.halfOpennessLabels[half.openness] ?? half.openness.rawValue)  ·  \(half.tagline)")
                            .font(.bbUI(12, weight: .medium))
                            .foregroundStyle(Color.bbTextMuted)
                            .multilineTextAlignment(.center)
                        HalfMapPreview(half: half)
                            .frame(maxHeight: 220)
                    }
                    .padding(12)
                    .background(Color.bbSlateCard)
                    .clipShape(RoundedRectangle(cornerRadius: BBMetrics.cardRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: BBMetrics.cardRadius, style: .continuous)
                            .stroke(Color.bbEspressoInk, lineWidth: 2)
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
                            .frame(maxWidth: .infinity, minHeight: 88)
                            .background(flow.previewBlueIndex == index ? Color.bbGold : Color.bbNavyDeep)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(Color.bbEspressoInk, lineWidth: 2)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("mapHalf-\(index)")
                    }
                }

                Text("Opponent side stays hidden until lock-in.")
                    .font(.bbUI(12, weight: .medium))
                    .foregroundStyle(Color.bbTextMuted)

                Spacer(minLength: 4)

                Button {
                    GameAudio.shared.play(.seamLock)
                    flow.lockArena()
                } label: {
                    Text("LOCK IN ARENA")
                        .font(.bbDisplay(18))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: BBMetrics.minTouch + 8)
                        .background(
                            LinearGradient(colors: [.bbGoldHi, .bbGold, .bbGoldDeep], startPoint: .top, endPoint: .bottom)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: BBMetrics.controlRadius, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: BBMetrics.controlRadius, style: .continuous)
                                .stroke(Color.bbEspressoInk, lineWidth: 2.5)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("lockArenaButton")
            }
            .padding(BBMetrics.screenPadding)
        }
    }
}

struct HalfMapPreview: View {
    let half: MapHalf

    var body: some View {
        Canvas { context, size in
            let cols = max(1, half.width)
            let rows = max(1, half.height)
            let tile = min(size.width / CGFloat(cols), size.height / CGFloat(rows))
            let originX = (size.width - tile * CGFloat(cols)) / 2
            let originY = (size.height - tile * CGFloat(rows)) / 2
            for row in 0..<rows {
                for col in 0..<cols {
                    let cell = half.cells[row][col]
                    let rect = CGRect(
                        x: originX + CGFloat(col) * tile,
                        y: originY + CGFloat(row) * tile,
                        width: tile - 0.6,
                        height: tile - 0.6
                    )
                    let color: Color
                    if cell.kind == .wall || !cell.walkable {
                        color = Color.bbEspressoInkSoft
                    } else if cell.isDeployZone {
                        color = Color.bbGold
                    } else if cell.isConnectorGate {
                        color = Color.bbBlueHi
                    } else {
                        color = half.side == .blue ? Color.bbBlue.opacity(0.55) : Color.bbRed.opacity(0.55)
                    }
                    context.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(color))
                }
            }
        }
        .accessibilityLabel("\(half.displayName) preview")
    }
}
