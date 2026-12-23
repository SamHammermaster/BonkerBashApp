import SwiftUI

/// Portrait Draft Showdown overlay: map stays visible, three cards sit on the bottom.
struct EscalationDraftOverlay: View {
    @ObservedObject var flow: PlayNowFlow
    var onBackHome: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            topBar
            if let callout = flow.escalationCallout {
                calloutBanner(callout)
            }
            Spacer(minLength: 0)
                .allowsHitTesting(false)
            if let toast = flow.escalationToast {
                toastBanner(toast)
            }
            if let squad = flow.selectedEscalationSquad {
                tweakBar(squad)
            }
            bottomPanel
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 8)
        .background(
            LinearGradient(
                colors: [Color.clear, Color.bbNavyDeep.opacity(0.18), Color.bbNavyDeep.opacity(0.55)],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("escalationDraftOverlay")
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            Button("HOME", action: onBackHome)
                .buttonStyle(MatchChromeButtonStyle())
                .accessibilityIdentifier("matchHomeButton")
            Spacer(minLength: 4)
            VStack(spacing: 2) {
                Text("ROUND \(flow.match?.round ?? 2)/\(MatchFsm.maxRounds)")
                    .font(.bbDisplay(13))
                    .foregroundStyle(Color.bbEspressoInk)
                Text(phaseChip)
                    .font(.bbUI(11, weight: .bold))
                    .foregroundStyle(Color.bbEspressoInkSoft)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Color.bbParchment.opacity(0.92))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Color.bbEspressoInk, lineWidth: 1.6)
            )
            Spacer(minLength: 4)
            Text("BLUE \(flow.match?.blueWins ?? 0)–\(flow.match?.redWins ?? 0) RED")
                .font(.bbDisplay(11))
                .foregroundStyle(Color.bbText)
                .padding(.horizontal, 8)
                .frame(minHeight: 32)
                .background(Color.bbNavy.opacity(0.88))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .padding(.top, 6)
        .safeAreaPadding(.top, 4)
    }

    private var phaseChip: String {
        switch flow.escalationStageMode {
        case .chooseDeployPoint:
            return "PICK A SPOT"
        case .placeNewTroop:
            return "PLACE TROOP"
        case .ready:
            return "READY FOR BATTLE"
        case .chooseCard:
            let remaining = flow.match?.bluePicksRemaining ?? 0
            let done = flow.match?.bluePicksDoneThisRound ?? 0
            let total = remaining + done
            let cycle = min(total, done + 1)
            return "CYCLE \(cycle) OF \(max(total, 1))"
        }
    }

    private func calloutBanner(_ text: String) -> some View {
        Text(text)
            .font(.bbUI(12, weight: .bold))
            .foregroundStyle(Color.bbText)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(Color.bbNavyDeep.opacity(0.88))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.bbGold.opacity(0.7), lineWidth: 2)
            )
            .allowsHitTesting(false)
            .accessibilityIdentifier("escalationCallout")
    }

    private func toastBanner(_ text: String) -> some View {
        Text(text)
            .font(.bbDisplay(12))
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.bbEmeraldDeep.opacity(0.94))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.bbEspressoInk, lineWidth: 2)
            )
            .allowsHitTesting(false)
    }

    private func tweakBar(_ squad: MatchSquad) -> some View {
        let bonker = BonkerRoster.definition(for: squad.bonkerId)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                BundleImage.image(named: bonker.name)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 36, height: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(bonker.name) ×\(squad.unitCount) \(CombatStatsCatalog.tierScaling[squad.tier]?.stars ?? "")")
                        .font(.bbDisplay(13))
                        .foregroundStyle(Color.bbGoldHi)
                    Text("Drag on the map to redraw the arrow, or swap play style.")
                        .font(.bbUI(11, weight: .medium))
                        .foregroundStyle(Color.bbTextSoft)
                }
                Spacer()
                Button("DONE") { flow.clearEscalationSquadSelection() }
                    .font(.bbDisplay(11))
                    .foregroundStyle(Color.bbEspressoInk)
                    .padding(.horizontal, 10)
                    .frame(minHeight: 32)
                    .background(Color.bbGold)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .accessibilityIdentifier("escalationTweakDoneButton")
            }
            HStack(spacing: 6) {
                ForEach(TroopOrders.orders(for: squad.bonkerId), id: \.id) { order in
                    Button(order.shortLabel.uppercased()) {
                        flow.tweakEscalationSquad(order: order.id)
                    }
                    .font(.bbDisplay(11))
                    .foregroundStyle(squad.order == order.id ? Color.white : Color.bbText)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: BBMetrics.minTouch)
                    .background(squad.order == order.id ? Color.bbEmerald : Color.bbNavy)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(Color.bbEspressoInk, lineWidth: 2)
                    )
                    .accessibilityIdentifier("escalationOrder-\(order.id.rawValue)")
                }
            }
        }
        .padding(10)
        .background(Color.bbNavyDeep.opacity(0.94))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.bbGold, lineWidth: 2.5)
        )
        .accessibilityIdentifier("escalationTweakBar")
    }

    @ViewBuilder
    private var bottomPanel: some View {
        switch flow.escalationStageMode {
        case .chooseDeployPoint:
            deployPointPanel
        case .chooseCard:
            cardPanel
        case .placeNewTroop:
            placePanel
        case .ready:
            readyPanel
        }
    }

    private var cardPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("UPGRADE CYCLE")
                    .font(.bbDisplay(14))
                    .foregroundStyle(.white)
                Spacer()
                cyclePips
            }
            if flow.match?.blueComebackBonus == true {
                Text("COMEBACK BONUS · +1 EXTRA PICK")
                    .font(.bbDisplay(11))
                    .foregroundStyle(Color.bbEspressoInk)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(Color.bbGold)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .accessibilityIdentifier("escalationComebackBanner")
            }
            Text(flow.highlightedOffer == nil
                 ? "Tap a card to preview. Tap again to confirm."
                 : "Previewing. Tap the same card again, or CONFIRM.")
                .font(.bbUI(11, weight: .medium))
                .foregroundStyle(Color.bbTextSoft)

            HStack(alignment: .top, spacing: 6) {
                ForEach(flow.match?.blueOffers ?? [], id: \.id) { offer in
                    offerCard(offer)
                }
            }

            if flow.highlightedOffer != nil {
                Button {
                    flow.confirmHighlightedOffer()
                } label: {
                    Text("CONFIRM CARD")
                        .font(.bbDisplay(14))
                        .foregroundStyle(Color.bbEspressoInk)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 40)
                        .background(Color.bbGold)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("escalationConfirmOfferButton")
            }
        }
        .padding(8)
        .background(panelBackground)
        .accessibilityIdentifier("escalationCardPanel")
    }

    private var cyclePips: some View {
        let remaining = flow.match?.bluePicksRemaining ?? 0
        let done = flow.match?.bluePicksDoneThisRound ?? 0
        let total = max(1, remaining + done)
        return HStack(spacing: 5) {
            ForEach(0..<total, id: \.self) { index in
                Circle()
                    .fill(index < done ? Color.bbEmerald : (index == done ? Color.bbGold : Color.white.opacity(0.2)))
                    .frame(width: 10, height: 10)
                    .overlay(Circle().stroke(Color.bbEspressoInk, lineWidth: 1.5))
            }
        }
    }

    private func offerCard(_ offer: ChaosOffer) -> some View {
        let bonker = BonkerRoster.definition(for: offer.bonkerId)
        let highlighted = flow.highlightedOfferId == offer.id
        return Button {
            flow.chooseEscalationOffer(offer)
        } label: {
            VStack(spacing: 4) {
                ZStack(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(
                            RadialGradient(
                                colors: [Color.white.opacity(0.42), Color.bbNavyDeep.opacity(0.55)],
                                center: .center,
                                startRadius: 4,
                                endRadius: 36
                            )
                        )
                        .frame(width: 52, height: 52)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Color.bbEspressoInk, lineWidth: 2)
                        )
                    BundleImage.image(named: bonker.name)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 46, height: 46)
                    Text(crest(for: offer))
                        .font(.bbDisplay(9))
                        .foregroundStyle(offer.kind == .upgradeTroop ? Color.bbEspressoInk : .white)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(crestFill(for: offer.kind))
                        .clipShape(Capsule())
                        .offset(y: 6)
                }
                .padding(.bottom, 4)

                Text(badge(for: offer.kind))
                    .font(.bbDisplay(8))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(badgeFill(for: offer.kind))
                    .clipShape(Capsule())
                Text(offer.title.uppercased())
                    .font(.bbDisplay(11))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
                Text(statsLine(for: offer))
                    .font(.bbUI(9, weight: .bold))
                    .foregroundStyle(Color.bbGoldHi)
                    .multilineTextAlignment(.center)
                    .lineLimit(1)
                Text(highlighted ? "TAP AGAIN" : "PREVIEW")
                    .font(.bbDisplay(9))
                    .foregroundStyle(Color.bbGoldHi)
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 118, alignment: .top)
            .background(cardFill(for: offer.kind))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(highlighted ? Color.bbGoldHi : cardStroke(for: offer.kind), lineWidth: highlighted ? 4 : 3)
            )
            .shadow(color: Color.bbEspressoInk.opacity(0.45), radius: 0, y: 5)
            .scaleEffect(highlighted ? 1.04 : 1)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("escalationOffer-\(offer.kind.rawValue)-\(offer.bonkerId.rawValue)")
        .accessibilityAddTraits(highlighted ? .isSelected : [])
    }

    private var placePanel: some View {
        let offer = flow.placingOffer
        let bonker = offer.map { BonkerRoster.definition(for: $0.bonkerId) }
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                if let bonker {
                    BundleImage.image(named: bonker.name)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 48, height: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("DROP \(bonker.name.uppercased()) ×\(bonker.baseSquadSize)")
                            .font(.bbDisplay(14))
                            .foregroundStyle(.white)
                        Text(flow.placingDeployZone == nil
                             ? "Tap a glowing Blue ring. Occupied rings stack."
                             : "Ring chosen. Drag to bend the path, then DROP.")
                            .font(.bbUI(11, weight: .medium))
                            .foregroundStyle(Color.bbTextSoft)
                    }
                }
                Spacer()
            }
            HStack(spacing: 6) {
                ForEach(TroopOrders.orders(for: offer?.bonkerId ?? .grumple), id: \.id) { order in
                    Button(order.shortLabel.uppercased()) {
                        flow.setPlacingOrder(order.id)
                    }
                    .font(.bbDisplay(11))
                    .foregroundStyle(flow.placingOrder == order.id ? .white : Color.bbText)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: BBMetrics.minTouch)
                    .background(flow.placingOrder == order.id ? Color.bbBlue : Color.bbNavy)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
            Button {
                flow.confirmNewTroopDrop()
            } label: {
                Text(flow.placingDeployZone == nil ? "PLACE TROOP TO CONTINUE" : "DROP ✓")
                    .font(.bbDisplay(16))
                    .foregroundStyle(flow.placingDeployZone == nil ? Color.bbTextMuted : Color.bbEspressoInk)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: BBMetrics.minTouch)
                    .background(flow.placingDeployZone == nil ? Color.bbNavy : Color.bbGold)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(flow.placingDeployZone == nil)
            .accessibilityIdentifier("escalationDropButton")

            Button("← CARDS") { flow.cancelNewTroopPlacement() }
                .font(.bbDisplay(12))
                .foregroundStyle(Color.bbText)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("escalationBackToCardsButton")
        }
        .padding(12)
        .background(panelBackground)
        .accessibilityIdentifier("escalationPlacePanel")
    }

    private var deployPointPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("PICK 1 NEW SPOT")
                .font(.bbDisplay(16))
                .foregroundStyle(Color.bbGoldHi)
            Text("The ring you claim stays on your side for the rest of the match.")
                .font(.bbUI(12, weight: .medium))
                .foregroundStyle(Color.bbTextSoft)
            ForEach(Array((flow.match?.pendingDeployPointChoices ?? []).enumerated()), id: \.element.id) { index, option in
                Button {
                    flow.selectNewDeployPoint(optionId: option.id)
                } label: {
                    HStack(spacing: 10) {
                        Text("\(index + 1)")
                            .font(.bbDisplay(18))
                            .foregroundStyle(Color.bbEspressoInk)
                            .frame(width: 36, height: 36)
                            .background(Color.bbGold)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(option.laneLabel)
                                .font(.bbDisplay(10))
                                .foregroundStyle(Color.bbBlueHi)
                            Text(option.title)
                                .font(.bbDisplay(14))
                                .foregroundStyle(.white)
                            Text(option.subtitle)
                                .font(.bbUI(11, weight: .medium))
                                .foregroundStyle(Color.bbTextSoft)
                        }
                        Spacer()
                        Text("CLAIM")
                            .font(.bbDisplay(11))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(Color.bbEmerald)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .padding(10)
                    .background(Color.bbNavy)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("escalationDeployPoint-\(index + 1)")
            }
        }
        .padding(12)
        .background(panelBackground)
        .accessibilityIdentifier("escalationDeployPointPanel")
    }

    private var readyPanel: some View {
        VStack(spacing: 8) {
            Text("ARMIES LOCKED")
                .font(.bbDisplay(16))
                .foregroundStyle(Color.bbGoldHi)
            Text("Tap a Blue squad to tweak path or stance, then fight.")
                .font(.bbUI(12, weight: .medium))
                .foregroundStyle(Color.bbTextSoft)
            Button {
                flow.startEscalationCombat()
            } label: {
                Text("FIGHT ROUND \(flow.match?.round ?? 2)")
                    .font(.bbDisplay(16))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: BBMetrics.minTouch + 4)
                    .background(Color.bbEmerald)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.bbEspressoInk, lineWidth: 2)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("escalationFightButton")
        }
        .padding(12)
        .background(panelBackground)
        .accessibilityIdentifier("escalationReadyPanel")
    }

    private var panelBackground: some View {
        RoundedRectangle(cornerRadius: 20, style: .continuous)
            .fill(Color.bbNavyDeep.opacity(0.94))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Color.bbGold, lineWidth: 3)
            )
    }

    private func badge(for kind: ChaosOfferKind) -> String {
        switch kind {
        case .newTroop: return "NEW TROOP"
        case .upgradeTroop: return "UPGRADE ALL"
        case .doubleTroop: return "2× ALL SPOTS"
        }
    }

    private func crest(for offer: ChaosOffer) -> String {
        switch offer.kind {
        case .newTroop:
            let size = BonkerRoster.definition(for: offer.bonkerId).baseSquadSize
            let stars = CombatStatsCatalog.tierScaling[offer.grantTier ?? .one]?.stars ?? "★"
            return "×\(size) \(stars)"
        case .upgradeTroop:
            let from = CombatStatsCatalog.tierScaling[offer.fromTier ?? .one]?.stars ?? "★"
            let to = CombatStatsCatalog.tierScaling[offer.toTier ?? .two]?.stars ?? "★★"
            return "\(from)→\(to)"
        case .doubleTroop:
            return "2×"
        }
    }

    private func statsLine(for offer: ChaosOffer) -> String {
        let matching = (flow.match?.squads ?? []).filter { $0.side == .blue && $0.bonkerId == offer.bonkerId }
        switch offer.kind {
        case .newTroop:
            let bonker = BonkerRoster.definition(for: offer.bonkerId)
            return "×\(bonker.baseSquadSize) units · \(bonker.shortRole)"
        case .upgradeTroop:
            let from = CombatStatsCatalog.tierScaling[offer.fromTier ?? matching.first?.tier ?? .one] ?? CombatStatsCatalog.tierScaling[.one]!
            let to = CombatStatsCatalog.tierScaling[offer.toTier ?? .two] ?? CombatStatsCatalog.tierScaling[.two]!
            let hp = Int(((to.hpMult / from.hpMult) - 1) * 100)
            let dmg = Int(((to.dmgMult / from.dmgMult) - 1) * 100)
            let spots = offer.affectedSquadCount ?? matching.count
            return "+\(hp)% HP · +\(dmg)% DMG · \(spots) spot\(spots == 1 ? "" : "s")"
        case .doubleTroop:
            let before = offer.totalUnitsBefore ?? matching.reduce(0) { $0 + $1.unitCount }
            let after = offer.totalUnitsAfter ?? before
            return "×\(before) → ×\(after) total"
        }
    }

    private func cardFill(for kind: ChaosOfferKind) -> Color {
        switch kind {
        case .newTroop: return Color.bbBlueDeep.opacity(0.92)
        case .upgradeTroop: return Color.bbNavyHi.opacity(0.95)
        case .doubleTroop: return Color.bbPurpleDeep.opacity(0.94)
        }
    }

    private func cardStroke(for kind: ChaosOfferKind) -> Color {
        switch kind {
        case .newTroop: return Color.bbEmeraldHi
        case .upgradeTroop: return Color.bbBlueHi
        case .doubleTroop: return Color.bbGold
        }
    }

    private func badgeFill(for kind: ChaosOfferKind) -> Color {
        switch kind {
        case .newTroop: return Color.bbEmerald
        case .upgradeTroop: return Color.bbBlue
        case .doubleTroop: return Color.bbGoldDeep
        }
    }

    private func crestFill(for kind: ChaosOfferKind) -> Color {
        switch kind {
        case .newTroop: return Color.bbEmerald
        case .upgradeTroop: return Color.bbGold
        case .doubleTroop: return Color.bbGold
        }
    }
}
