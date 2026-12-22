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
        GeometryReader { geo in
            ZStack(alignment: .top) {
                LinearGradient(
                    colors: [Color.bbSkyTop, Color(bbHex: 0x3A9BE0), Color(bbHex: 0x2478B8)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                if flow.board != nil {
                    VStack(spacing: 0) {
                        CartoonArenaView(
                            flow: flow,
                            reducedMotion: store.profile.settings.reducedMotion
                        )
                        .padding(.top, arenaTopPad)
                        .frame(height: geo.size.height * arenaFraction)
                        Spacer(minLength: 0)
                    }
                    .ignoresSafeArea(edges: .bottom)
                }

                overlay
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .onChange(of: flow.phase) { _, phase in
            guard phase == .matchSummary else { return }
            _ = store.applyMatchSummaryIfPresent(flow.match)
        }
        .onAppear {
            syncMusic()
            if flow.phase == .matchSummary {
                _ = store.applyMatchSummaryIfPresent(flow.match)
            }
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-bbFullMatchSmoke") {
                Task { @MainActor in
                    try? flow.runFullMatchForHarness()
                }
            } else if args.contains("-bbCombatSmoke") {
                Task { @MainActor in
                    try? flow.runHarnessThroughDeploy(bluePick: 0)
                }
            } else if args.contains("-bbEscalationSmoke") {
                Task { @MainActor in
                    try? flow.runHarnessThroughDeploy(bluePick: 0)
                    flow.runCombatToCompletionForHarness()
                    flow.continueFromRoundResult()
                }
            }
        }
        .onChange(of: flow.phase) { _, _ in
            syncMusic()
        }
        .onDisappear {
            GameAudio.shared.setStage(.menu)
        }
    }

    /// Web battle keeps the island in the upper band; portrait cards sit underneath.
    private var arenaFraction: CGFloat {
        switch flow.phase {
        case .escalation:
            return 0.56
        case .combat, .roundResult, .matchSummary:
            return 0.70
        default:
            return 0.82
        }
    }

    private var arenaTopPad: CGFloat {
        switch flow.phase {
        case .combat, .roundResult, .matchSummary:
            return 92
        case .deploying, .escalation, .versusHandoff:
            return 52
        default:
            return 0
        }
    }

    private func syncMusic() {
        let stage = MatchMusic.stage(
            phase: flow.phase,
            roundWinner: flow.match?.lastOutcome?.winner,
            matchWinner: flow.match?.rewards?.winner
        )
        GameAudio.shared.setStage(stage)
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
