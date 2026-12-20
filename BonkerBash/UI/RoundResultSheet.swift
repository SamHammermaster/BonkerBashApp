import SwiftUI

struct RoundResultSheet: View {
    @ObservedObject var flow: PlayNowFlow

    var body: some View {
        let outcome = flow.match?.lastOutcome
        let blueWon = outcome?.winner == .blue
        ZStack {
            Color.bbNavyDeep.opacity(0.72).ignoresSafeArea()
            VStack(spacing: 12) {
                Text(blueWon ? "ROUND \(flow.match?.round ?? 1) VICTORY!" : "ROUND \(flow.match?.round ?? 1) DEFEAT")
                    .font(.bbDisplay(22))
                    .foregroundStyle(blueWon ? Color.bbGoldHi : Color.bbRedHi)
                    .multilineTextAlignment(.center)

                Text("BLUE \(flow.match?.blueWins ?? 0)  —  \(flow.match?.redWins ?? 0) RED")
                    .font(.bbDisplay(16))
                    .foregroundStyle(Color.bbText)

                if let outcome {
                    Text(resultLine(outcome))
                        .font(.bbUI(13, weight: .medium))
                        .foregroundStyle(Color.bbTextSoft)
                        .multilineTextAlignment(.center)
                    if let mvp = outcome.mvpBonkerId {
                        Text("Round MVP: \(BonkerRoster.definition(for: mvp).name)  ·  \(outcome.mvpDamage) dmg")
                            .font(.bbUI(13, weight: .semibold))
                            .foregroundStyle(Color.bbGoldHi)
                    }
                }

                Button {
                    flow.continueFromRoundResult()
                } label: {
                    Text("CONTINUE")
                        .font(.bbDisplay(16))
                        .foregroundStyle(Color.bbEspressoInk)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: BBMetrics.minTouch)
                        .background(Color.bbGold)
                        .clipShape(RoundedRectangle(cornerRadius: BBMetrics.controlRadius, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: BBMetrics.controlRadius, style: .continuous)
                                .stroke(Color.bbEspressoInk, lineWidth: 2)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("roundResultContinueButton")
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
        .accessibilityIdentifier("roundResultSheet")
    }

    private func resultLine(_ outcome: CombatRoundOutcome) -> String {
        if outcome.reason == "elimination" {
            return "Elimination in \(Int(outcome.durationSec.rounded()))s · Survivors Blue \(outcome.blueSurvivors) vs Red \(outcome.redSurvivors)"
        }
        return "Time up · HP Blue \(outcome.blueHpPct)% vs Red \(outcome.redHpPct)%"
    }
}
