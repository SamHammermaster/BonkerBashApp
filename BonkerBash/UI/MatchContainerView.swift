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
        ZStack(alignment: .top) {
            StorybookMatchBackdrop()

            if flow.board != nil {
                CartoonArenaView(
                    flow: flow,
                    reducedMotion: store.profile.settings.reducedMotion
                )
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
        VStack(spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                Button("HOME") { dismiss() }
                    .buttonStyle(MatchChromeButtonStyle())
                    .accessibilityIdentifier("matchHomeButton")
                Spacer(minLength: 4)
                if let board = flow.board {
                    Text(deployHintText(board))
                        .font(.bbDisplay(12))
                        .foregroundStyle(Color.bbEspressoInk)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.bbParchment.opacity(0.94))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Color.bbEspressoInk, lineWidth: 2))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .accessibilityIdentifier("deployHint")
                }
            }
            .padding(.horizontal, BBMetrics.screenPadding)
            .safeAreaPadding(.top, 8)
            Spacer()
            if flow.board?.isBlueTurn == true {
                DeployHandView(flow: flow)
                    .padding(.horizontal, 10)
                    .padding(.bottom, 6)
                    .safeAreaPadding(.bottom, 8)
            }
        }
    }
}

struct DeployHandView: View {
    @ObservedObject var flow: PlayNowFlow

    var body: some View {
        let board = flow.board
        let selected = board?.selectedBonkerId
        VStack(alignment: .leading, spacing: 6) {
            Text(selected == nil ? "CHOOSE A BONKER" : "TAP A RING TO PREVIEW")
                .font(.bbDisplay(12))
                .foregroundStyle(Color.bbGoldHi)
            HStack(alignment: .top, spacing: 8) {
                ForEach(board?.deployHand ?? [], id: \.self) { id in
                    deployCard(id, selected: selected == id)
                }
            }
        }
        .padding(10)
        .background(Color.bbNavyDeep.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.bbGold, lineWidth: 2.5)
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("deployHand")
    }

    private func deployCard(_ id: BonkerId, selected: Bool) -> some View {
        let bonker = BonkerRoster.definition(for: id)
        return Button {
            GameAudio.shared.play(.pop)
            flow.board?.selectBonker(id)
        } label: {
            VStack(spacing: 3) {
                BundleImage.image(named: bonker.name)
                    .resizable()
                    .scaledToFit()
                    .frame(height: 44)
                Text(bonker.name.uppercased())
                    .font(.bbDisplay(11))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(bonker.shortRole.uppercased())
                    .font(.bbUI(10, weight: .bold))
                    .foregroundStyle(Color.bbGoldHi)
                Text(selected ? "SELECTED" : "TAP")
                    .font(.bbDisplay(9))
                    .foregroundStyle(selected ? Color.bbEspressoInk : Color.bbTextSoft)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(selected ? Color.bbGold : Color.bbNavy)
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity)
            .background(selected ? Color.bbBlueDeep : Color.bbNavy)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(selected ? Color.bbGold : Color.bbEspressoInk, lineWidth: selected ? 3 : 2)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("deployCard-\(id.rawValue)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

func deployHintText(_ board: ArenaBoardModel) -> String {
    switch board.playPhase {
    case .combat:
        return "COMBAT  ·  PATHS DIMMED"
    case .deploying:
        if board.isBlueTurn {
            let placed = Deployment.squads(for: .blue, state: board.deployment).count + 1
            if board.selectedBonkerId == nil {
                return "PICK A CARD  ·  SQUAD \(placed) OF 3"
            }
            return board.draftZone == nil
                ? "TAP A RING  ·  SQUAD \(placed) OF 3"
                : "PREVIEW  ·  DRAG TO BEND PATH"
        }
        return "RED DEPLOYING"
    }
}

#Preview {
    MatchContainerView(store: GuestProfileStore(defaults: UserDefaults(suiteName: "preview.match")!))
}
