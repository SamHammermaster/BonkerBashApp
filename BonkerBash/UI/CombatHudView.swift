import SwiftUI

struct CombatHudView: View {
    @ObservedObject var flow: PlayNowFlow
    var onBackHome: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Button("HOME", action: onBackHome)
                    .buttonStyle(MatchChromeButtonStyle())
                    .accessibilityIdentifier("matchHomeButton")

                Spacer(minLength: 4)

                scoreboard

                Spacer(minLength: 4)

                Button("\(flow.speed)×") {
                    flow.toggleSpeed()
                }
                .buttonStyle(MatchChromeButtonStyle())
                .accessibilityIdentifier("combatSpeedButton")

                Button(flow.paused ? "PLAY" : "PAUSE") {
                    flow.togglePause()
                }
                .buttonStyle(MatchChromeButtonStyle())
                .accessibilityIdentifier("combatPauseButton")
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.bbNavyDeep.opacity(0.8))
                    Capsule()
                        .fill(flow.combatSim?.overtimeActive == true ? Color.bbRed : Color.bbGold)
                        .frame(width: max(8, geo.size.width * flow.combatProgress))
                }
            }
            .frame(height: 8)
        }
        .padding(.horizontal, BBMetrics.screenPadding)
        .padding(.top, 8)
        .accessibilityIdentifier("combatHud")
    }

    private var scoreboard: some View {
        HStack(spacing: 8) {
            Text("\(flow.blueAlive)")
                .font(.bbDisplay(14))
                .foregroundStyle(Color.bbBlueHi)
            winPips(count: flow.match?.blueWins ?? 0, color: .bbBlueHi)
            VStack(spacing: 1) {
                Text("R\(flow.match?.round ?? 1)/\(MatchFsm.maxRounds)")
                    .font(.bbDisplay(12))
                    .foregroundStyle(Color.bbText)
                Text("\(flow.combatRemainingSec)s")
                    .font(.bbUI(11, weight: .bold))
                    .foregroundStyle(Color.bbGoldHi)
            }
            winPips(count: flow.match?.redWins ?? 0, color: .bbRedHi)
            Text("\(flow.redAlive)")
                .font(.bbDisplay(14))
                .foregroundStyle(Color.bbRedHi)
        }
        .padding(.horizontal, 10)
        .frame(minHeight: BBMetrics.minTouch)
        .background(Color.bbNavy.opacity(0.9))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color.bbEspressoInk, lineWidth: 2))
    }

    private func winPips(count: Int, color: Color) -> some View {
        HStack(spacing: 3) {
            ForEach(0..<MatchFsm.winsTarget, id: \.self) { index in
                Circle()
                    .fill(index < count ? color : Color.bbNavyDeep)
                    .frame(width: 8, height: 8)
                    .overlay(Circle().stroke(Color.bbEspressoInk, lineWidth: 1))
            }
        }
    }
}
