import SwiftUI

struct MatchContainerView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var flow = PlayNowFlow()

    var body: some View {
        ZStack {
            Color.bbNavyDeep.ignoresSafeArea()

            if flow.board != nil {
                ArenaSKView(flow: flow)
                    .ignoresSafeArea()
            }

            overlay
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
    }

    @ViewBuilder
    private var overlay: some View {
        switch flow.phase {
        case .deck:
            DeckSelectSheet(flow: flow, onBackHome: { dismiss() })
        case .mapDraft:
            MapDraftSheet(flow: flow, onBackHome: { dismiss() })
        case .deploying:
            deployingChrome
        case .versusHandoff:
            VersusHandoffView(
                kicker: flow.versusKicker,
                blue: flow.match?.squads.filter { $0.side == .blue } ?? [],
                red: flow.match?.squads.filter { $0.side == .red } ?? []
            )
        case .combat:
            VStack {
                CombatHudView(flow: flow, onBackHome: { dismiss() })
                Spacer()
            }
        case .roundResult:
            RoundResultSheet(flow: flow)
        case .escalationPlaceholder:
            EscalationPlaceholderSheet(flow: flow)
        case .matchSummary:
            MatchSummarySheet(flow: flow, onBackHome: { dismiss() })
        }
    }

    private var deployingChrome: some View {
        VStack {
            HStack {
                Button("HOME") { dismiss() }
                    .buttonStyle(MatchChromeButtonStyle())
                    .accessibilityIdentifier("matchHomeButton")
                Spacer()
            }
            .padding(.leading, BBMetrics.screenPadding)
            .safeAreaPadding(.top, 8)
            Spacer()
        }
    }
}

#Preview {
    MatchContainerView()
}
