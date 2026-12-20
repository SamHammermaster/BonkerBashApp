import SwiftUI

struct MatchContainerView: View {
    @ObservedObject var store: GuestProfileStore
    @Environment(\.dismiss) private var dismiss
    @StateObject private var flow: PlayNowFlow

    init(store: GuestProfileStore) {
        self.store = store
        _flow = StateObject(wrappedValue: PlayNowFlow(initialDeck: store.profile.squad.ids))
    }

    var body: some View {
        ZStack {
            Color.bbNavyDeep.ignoresSafeArea()

            if flow.board != nil {
                ArenaSCNView(flow: flow)
                    .ignoresSafeArea()
            }

            overlay
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .onChange(of: flow.phase) { _, phase in
            guard phase == .matchSummary else { return }
            _ = store.applyMatchSummaryIfPresent(flow.match)
        }
        .onAppear {
            if flow.phase == .matchSummary {
                _ = store.applyMatchSummaryIfPresent(flow.match)
            }
            if ProcessInfo.processInfo.arguments.contains("-bbEscalationSmoke") {
                Task { @MainActor in
                    try? flow.runHarnessThroughDeploy(bluePick: 0)
                    flow.runCombatToCompletionForHarness()
                    flow.continueFromRoundResult()
                }
            }
        }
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
        case .escalation:
            EscalationDraftOverlay(flow: flow, onBackHome: { dismiss() })
        case .matchSummary:
            MatchSummarySheet(flow: flow, onBackHome: {
                _ = store.applyMatchSummaryIfPresent(flow.match)
                dismiss()
            })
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
    MatchContainerView(store: GuestProfileStore(defaults: UserDefaults(suiteName: "preview.match")!))
}
