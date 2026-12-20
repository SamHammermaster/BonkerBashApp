import SwiftUI

struct VersusHandoffView: View {
    let kicker: String
    let blue: [MatchSquad]
    let red: [MatchSquad]

    var body: some View {
        ZStack {
            Color.bbNavyDeep.opacity(0.82).ignoresSafeArea()
            VStack(spacing: 18) {
                Text(kicker)
                    .font(.bbDisplay(16))
                    .foregroundStyle(Color.bbGoldHi)
                HStack(alignment: .center, spacing: 12) {
                    sideColumn(squads: blue, side: .blue)
                    Text("VS")
                        .font(.bbDisplay(28))
                        .foregroundStyle(Color.bbGold)
                    sideColumn(squads: red, side: .red)
                }
                Text("Armies lock. Combat starts.")
                    .font(.bbUI(13, weight: .medium))
                    .foregroundStyle(Color.bbTextSoft)
            }
            .padding(BBMetrics.screenPadding)
        }
        .accessibilityIdentifier("versusHandoff")
        .accessibilityAddTraits(.isModal)
    }

    private func sideColumn(squads: [MatchSquad], side: ArenaSide) -> some View {
        VStack(spacing: 8) {
            ForEach(grouped(squads), id: \.id) { card in
                VStack(spacing: 4) {
                    BundleImage.image(named: BonkerRoster.definition(for: card.bonkerId).name)
                        .resizable()
                        .scaledToFit()
                        .frame(height: 52)
                    Text("×\(card.unitCount) \(BonkerRoster.definition(for: card.bonkerId).name)")
                        .font(.bbDisplay(11))
                        .foregroundStyle(Color.bbText)
                    Text("Level \(card.tier.rawValue)")
                        .font(.bbUI(10, weight: .medium))
                        .foregroundStyle(Color.bbTextMuted)
                }
                .padding(8)
                .frame(maxWidth: .infinity)
                .background(side == .blue ? Color.bbBlueDeep.opacity(0.85) : Color.bbRedDeep.opacity(0.85))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.bbEspressoInk, lineWidth: 2)
                )
            }
        }
        .frame(maxWidth: .infinity)
    }

    private struct GroupedCard: Identifiable {
        var id: String
        var bonkerId: BonkerId
        var unitCount: Int
        var tier: SquadTier
    }

    private func grouped(_ squads: [MatchSquad]) -> [GroupedCard] {
        var order: [String] = []
        var map: [String: GroupedCard] = [:]
        for squad in squads {
            let key = "\(squad.bonkerId.rawValue):\(squad.tier.rawValue)"
            if var existing = map[key] {
                existing.unitCount += squad.unitCount
                map[key] = existing
            } else {
                order.append(key)
                map[key] = GroupedCard(id: key, bonkerId: squad.bonkerId, unitCount: squad.unitCount, tier: squad.tier)
            }
        }
        return order.compactMap { map[$0] }
    }
}
