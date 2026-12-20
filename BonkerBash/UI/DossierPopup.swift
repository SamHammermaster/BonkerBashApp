import SwiftUI

struct DossierPopup: View {
    var bonkerId: BonkerId
    var onClose: () -> Void

    var body: some View {
        let definition = BonkerRoster.definition(for: bonkerId)
        let dossier = BonkerDossiers.dossier(for: bonkerId)
        let stats = CombatStatsCatalog.byId[bonkerId]
        let orders = definition.orderCategory == .melee ? TroopOrders.melee : TroopOrders.ranged

        ZStack {
            Color.black.opacity(0.45)
                .ignoresSafeArea()
                .onTapGesture(perform: onClose)

            StorybookPanel {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top, spacing: 12) {
                        BonkerPortrait(id: bonkerId, size: 84, selected: true)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(definition.name.uppercased())
                                .font(.bbDisplay(22))
                                .foregroundStyle(Color.bbEspressoInk)
                            Text("\(definition.className) · \(definition.roleTitle)")
                                .font(.bbUI(13, weight: .semibold))
                                .foregroundStyle(Color.bbEspressoInkSoft)
                            Text(definition.squadSizeLabel)
                                .font(.bbUI(12, weight: .medium))
                                .foregroundStyle(Color.bbEspressoInkSoft)
                        }
                        Spacer(minLength: 0)
                        Button(action: onClose) {
                            Image(systemName: "xmark")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(Color.bbEspressoInk)
                                .frame(width: 36, height: 36)
                                .background(Color.bbParchmentDeep)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Close dossier")
                    }

                    Text(definition.personality)
                        .font(.bbUI(14, weight: .medium))
                        .foregroundStyle(Color.bbEspressoInk)

                    dossierBlock(title: "Moves", body: dossier.moves)
                    dossierBlock(title: "Watch out", body: dossier.caution)

                    if let stats {
                        HStack(spacing: 8) {
                            statChip("HP", "\(Int(stats.baseHp))")
                            statChip("ATK", stats.attackDamage.formatted(.number.precision(.fractionLength(0...1))))
                            statChip("SPD", stats.moveSpeedTilesPerSec.formatted(.number.precision(.fractionLength(0...2))))
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("ORDERS")
                            .font(.bbDisplay(12))
                            .foregroundStyle(Color.bbEspressoInk)
                        ForEach(orders, id: \.id) { order in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(order.label)
                                    .font(.bbUI(13, weight: .bold))
                                    .foregroundStyle(Color.bbEspressoInk)
                                Text(dossier.reactions[order.id] ?? order.summary)
                                    .font(.bbUI(12, weight: .medium))
                                    .foregroundStyle(Color.bbEspressoInkSoft)
                            }
                        }
                    }

                    Button("GOT IT", action: onClose)
                        .buttonStyle(
                            ChunkyButtonStyle(
                                fillHi: .bbGoldHi,
                                fill: .bbGold,
                                fillDeep: .bbGoldDeep,
                                lip: .bbGoldLip,
                                foreground: Color.bbEspressoInk
                            )
                        )
                }
            }
            .padding(.horizontal, 20)
            .accessibilityIdentifier("dossierPopup")
        }
    }

    private func dossierBlock(title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title.uppercased())
                .font(.bbDisplay(12))
                .foregroundStyle(Color.bbEspressoInk)
            Text(body)
                .font(.bbUI(13, weight: .medium))
                .foregroundStyle(Color.bbEspressoInkSoft)
        }
    }

    private func statChip(_ label: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(label)
                .font(.bbUI(10, weight: .bold))
                .foregroundStyle(Color.bbEspressoInkSoft)
            Text(value)
                .font(.bbDisplay(14))
                .foregroundStyle(Color.bbEspressoInk)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Color.bbParchmentDeep)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.bbEspressoInk, lineWidth: 1.5)
        )
    }
}
