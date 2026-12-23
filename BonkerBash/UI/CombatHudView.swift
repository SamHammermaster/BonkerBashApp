import SwiftUI

struct CombatHudView: View {
    @ObservedObject var flow: PlayNowFlow
    var onBackHome: () -> Void

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                hudButton("HOME", id: "matchHomeButton", action: onBackHome)

                scoreboard
                    .frame(maxWidth: .infinity)

                hudButton("\(flow.speed)×", id: "combatSpeedButton") {
                    flow.toggleSpeed()
                }

                hudButton(flow.paused ? "PLAY" : "PAUSE", id: "combatPauseButton") {
                    flow.togglePause()
                }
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
        .padding(.horizontal, 10)
        .padding(.top, 4)
        .safeAreaPadding(.top, 6)
        .accessibilityIdentifier("combatHud")
    }

    private func hudButton(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.bbDisplay(11))
            .foregroundStyle(Color.bbText)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 8)
            .frame(minWidth: 52, minHeight: 36)
            .background(Color.bbNavy.opacity(0.92))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Color.bbEspressoInk, lineWidth: 2)
            )
            .accessibilityIdentifier(id)
    }

    private var scoreboard: some View {
        HStack(spacing: 6) {
            Text("\(flow.blueAlive)")
                .font(.bbDisplay(13))
                .foregroundStyle(Color.bbBlueHi)
                .accessibilityIdentifier("combatBlueAlive")
            winPips(count: flow.match?.blueWins ?? 0, color: .bbBlueHi)
            VStack(spacing: 0) {
                Text("R\(flow.match?.round ?? 1)/\(MatchFsm.maxRounds)")
                    .font(.bbDisplay(11))
                    .foregroundStyle(Color.bbText)
                    .accessibilityIdentifier("combatRoundLabel")
                Text("\(flow.combatRemainingSec)s")
                    .font(.bbUI(10, weight: .bold))
                    .foregroundStyle(Color.bbGoldHi)
            }
            winPips(count: flow.match?.redWins ?? 0, color: .bbRedHi)
            Text("\(flow.redAlive)")
                .font(.bbDisplay(13))
                .foregroundStyle(Color.bbRedHi)
                .accessibilityIdentifier("combatRedAlive")
        }
        .padding(.horizontal, 8)
        .frame(minHeight: 36)
        .background(Color.bbNavy.opacity(0.92))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color.bbEspressoInk, lineWidth: 2))
    }

    private func winPips(count: Int, color: Color) -> some View {
        HStack(spacing: 2) {
            ForEach(0..<MatchFsm.winsTarget, id: \.self) { index in
                Circle()
                    .fill(index < count ? color : Color.bbNavyDeep)
                    .frame(width: 6, height: 6)
                    .overlay(Circle().stroke(Color.bbEspressoInk, lineWidth: 1))
            }
        }
    }
}
