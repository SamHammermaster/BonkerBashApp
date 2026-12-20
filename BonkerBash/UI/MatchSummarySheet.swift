import SwiftUI

struct MatchSummarySheet: View {
    @ObservedObject var flow: PlayNowFlow
    var onBackHome: () -> Void

    var body: some View {
        let rewards = flow.match?.rewards
        let victory = rewards?.winner == .blue
        ZStack {
            Color.bbNavyDeep.opacity(0.78).ignoresSafeArea()
            VStack(spacing: 12) {
                Text(flow.summaryIsStub ? "ROUND COMPLETE" : (victory ? "VICTORY!" : "DEFEAT"))
                    .font(.bbDisplay(26))
                    .foregroundStyle(victory ? Color.bbGoldHi : Color.bbRedHi)

                Text(flow.summaryIsStub
                     ? "Summary stub after Round \(flow.match?.round ?? 1). Full first-to-4 continues from Escalation."
                     : (victory ? "Blue conquered the floating arena." : "Red claimed the floating arena."))
                    .font(.bbUI(13, weight: .medium))
                    .foregroundStyle(Color.bbTextSoft)
                    .multilineTextAlignment(.center)

                Text("BLUE \(flow.match?.blueWins ?? 0)  —  \(flow.match?.redWins ?? 0) RED")
                    .font(.bbDisplay(16))
                    .foregroundStyle(Color.bbText)

                if let rewards {
                    HStack(spacing: 10) {
                        rewardChip(label: "Trophies", value: rewards.trophyDelta >= 0 ? "+\(rewards.trophyDelta)" : "\(rewards.trophyDelta)")
                        rewardChip(label: "Sparks", value: "+\(rewards.sparksEarned)")
                    }
                }

                if let history = flow.match?.roundHistory, !history.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(history, id: \.round) { record in
                            Text("R\(record.round) \(record.outcome.winner == .blue ? "WIN" : "LOSS")")
                                .font(.bbUI(10, weight: .bold))
                                .foregroundStyle(Color.bbText)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                                .background(record.outcome.winner == .blue ? Color.bbBlueDeep : Color.bbRedDeep)
                                .clipShape(Capsule())
                        }
                    }
                }

                HStack(spacing: 10) {
                    Button("HOME", action: onBackHome)
                        .buttonStyle(MatchChromeButtonStyle())
                        .accessibilityIdentifier("summaryHomeButton")
                    Button {
                        flow.playAgain()
                    } label: {
                        Text("PLAY AGAIN")
                            .font(.bbDisplay(14))
                            .foregroundStyle(Color.bbEspressoInk)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: BBMetrics.minTouch)
                            .background(Color.bbGold)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(Color.bbEspressoInk, lineWidth: 2)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("playAgainButton")
                }
            }
            .padding(20)
            .background(Color.bbSlateCard)
            .clipShape(RoundedRectangle(cornerRadius: BBMetrics.cardRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: BBMetrics.cardRadius, style: .continuous)
                    .stroke(Color.bbEspressoInk, lineWidth: 3)
            )
            .padding(BBMetrics.screenPadding)
        }
        .accessibilityIdentifier("matchSummarySheet")
    }

    private func rewardChip(label: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(label.uppercased())
                .font(.bbUI(10, weight: .bold))
                .foregroundStyle(Color.bbTextMuted)
            Text(value)
                .font(.bbDisplay(16))
                .foregroundStyle(Color.bbGoldHi)
        }
        .frame(maxWidth: .infinity)
        .padding(10)
        .background(Color.bbNavyDeep)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
