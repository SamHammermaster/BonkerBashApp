import SwiftUI

struct EscalationPlaceholderSheet: View {
    @ObservedObject var flow: PlayNowFlow

    var body: some View {
        ZStack {
            Color.bbNavyDeep.opacity(0.72).ignoresSafeArea()
            VStack(spacing: 12) {
                Text("ESCALATION")
                    .font(.bbDisplay(20))
                    .foregroundStyle(Color.bbGoldHi)
                Text("Upgrade cards land in a later build. Continue auto-applies the first legal Blue picks and the AI opponent, then fights the next round.")
                    .font(.bbUI(14, weight: .medium))
                    .foregroundStyle(Color.bbTextSoft)
                    .multilineTextAlignment(.center)

                if let red = flow.match?.recentRedEscalations, !red.isEmpty {
                    Text("Red already locked \(red.count) upgrade\(red.count == 1 ? "" : "s").")
                        .font(.bbUI(12, weight: .medium))
                        .foregroundStyle(Color.bbTextMuted)
                }

                Button {
                    flow.continueFromEscalationPlaceholder()
                } label: {
                    Text("FIGHT NEXT ROUND")
                        .font(.bbDisplay(16))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: BBMetrics.minTouch)
                        .background(Color.bbEmerald)
                        .clipShape(RoundedRectangle(cornerRadius: BBMetrics.controlRadius, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: BBMetrics.controlRadius, style: .continuous)
                                .stroke(Color.bbEspressoInk, lineWidth: 2)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("escalationContinueButton")

                Button {
                    flow.finishToSummaryStub()
                } label: {
                    Text("MATCH SUMMARY")
                        .font(.bbDisplay(14))
                        .foregroundStyle(Color.bbText)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: BBMetrics.minTouch)
                        .background(Color.bbNavy)
                        .clipShape(RoundedRectangle(cornerRadius: BBMetrics.controlRadius, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: BBMetrics.controlRadius, style: .continuous)
                                .stroke(Color.bbEspressoInk, lineWidth: 2)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("escalationSummaryButton")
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
        .accessibilityIdentifier("escalationPlaceholder")
    }
}
