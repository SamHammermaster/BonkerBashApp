import SwiftUI

struct DeckSheet: View {
    @ObservedObject var store: GuestProfileStore
    var onClose: () -> Void
    var onInspect: (BonkerId) -> Void

    @State private var draft: [BonkerId] = []
    @State private var localDossier: BonkerId?

    var body: some View {
        NavigationStack {
            ZStack {
                HomeSkyBackdrop()
                VStack(spacing: 16) {
                    Text("Pick 4 of 5 Bonkers. Tap a portrait for the dossier.")
                        .font(.bbUI(14, weight: .medium))
                        .foregroundStyle(Color.bbText)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 8)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        ForEach(BonkerRoster.all, id: \.id) { bonker in
                            deckCard(bonker)
                        }
                    }

                    Text("\(draft.count) / 4 selected")
                        .font(.bbUI(13, weight: .semibold))
                        .foregroundStyle(Color.bbTextSoft)

                    Spacer(minLength: 0)

                    Button("SAVE SQUAD") {
                        if let squad = ProfileStore.toSquadTuple(draft) {
                            store.updateSquad(squad)
                            onClose()
                        }
                    }
                    .buttonStyle(
                        ChunkyButtonStyle(
                            fillHi: .bbGoldHi,
                            fill: .bbGold,
                            fillDeep: .bbGoldDeep,
                            lip: .bbGoldLip,
                            foreground: Color.bbEspressoInk
                        )
                    )
                    .disabled(ProfileStore.toSquadTuple(draft) == nil)
                    .opacity(ProfileStore.toSquadTuple(draft) == nil ? 0.55 : 1)
                    .accessibilityIdentifier("saveSquadButton")
                }
                .padding(BBMetrics.screenPadding)
            }
            .navigationTitle("Your Squad")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", action: onClose)
                        .foregroundStyle(Color.bbText)
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
            .overlay {
                if let localDossier {
                    DossierPopup(bonkerId: localDossier) {
                        self.localDossier = nil
                    }
                }
            }
        }
        .onAppear {
            draft = store.profile.squad.ids
        }
        .accessibilityIdentifier("deckSheet")
    }

    private func deckCard(_ bonker: BonkerDefinition) -> some View {
        let selected = draft.contains(bonker.id)
        return VStack(spacing: 8) {
            Button {
                draft = ProfileStore.toggleSquadMember(draft, bonkerId: bonker.id)
            } label: {
                VStack(spacing: 8) {
                    BonkerPortrait(id: bonker.id, size: 88, selected: selected)
                    Text(bonker.name.uppercased())
                        .font(.bbDisplay(14))
                        .foregroundStyle(Color.bbEspressoInk)
                    Text(bonker.shortRole)
                        .font(.bbUI(12, weight: .semibold))
                        .foregroundStyle(Color.bbEspressoInkSoft)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(selected ? Color.bbGoldHi.opacity(0.55) : Color.bbParchment)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(selected ? Color.bbGoldDeep : Color.bbEspressoInk, lineWidth: selected ? 3 : 2)
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("deckCard-\(bonker.id.rawValue)")
            .accessibilityAddTraits(selected ? .isSelected : [])

            Button("Dossier") {
                localDossier = bonker.id
                onInspect(bonker.id)
            }
            .font(.bbUI(12, weight: .bold))
            .foregroundStyle(Color.bbText)
            .accessibilityIdentifier("dossier-\(bonker.id.rawValue)")
        }
    }
}
