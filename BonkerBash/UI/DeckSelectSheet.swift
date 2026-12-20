import SwiftUI

struct DeckSelectSheet: View {
    @ObservedObject var flow: PlayNowFlow
    var onBackHome: () -> Void

    var body: some View {
        ZStack {
            LinearGradient(colors: [.bbNavyDeep, .bbNavy, .bbNavyHi], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                HStack {
                    Button("HOME", action: onBackHome)
                        .buttonStyle(MatchChromeButtonStyle())
                        .accessibilityIdentifier("deckHomeButton")
                    Spacer()
                    Text("\(flow.selectedDeck.count) / 4")
                        .font(.bbDisplay(14))
                        .foregroundStyle(flow.readyDeck == nil ? Color.bbTextSoft : Color.bbGoldHi)
                        .padding(.horizontal, 12)
                        .frame(minHeight: BBMetrics.minTouch)
                        .background(Color.bbNavyDeep.opacity(0.8))
                        .clipShape(Capsule())
                }

                Text("BUILD YOUR DECK")
                    .font(.bbDisplay(22))
                    .foregroundStyle(Color.bbText)

                Text(flow.readyDeck == nil
                     ? "Pick \(flow.remainingDeckPicks) more \(flow.remainingDeckPicks == 1 ? "card" : "cards")"
                     : "Pick 4 Bonkers for your battle deck")
                    .font(.bbUI(14, weight: .medium))
                    .foregroundStyle(Color.bbTextMuted)

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(BonkerRoster.all, id: \.id) { bonker in
                        deckCard(bonker)
                    }
                }

                Spacer(minLength: 8)

                Button {
                    GameAudio.shared.play(.confirm)
                    flow.confirmDeck()
                } label: {
                    Text(flow.readyDeck == nil ? "PICK \(flow.remainingDeckPicks) MORE" : "LOCK DECK")
                        .font(.bbDisplay(18))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: BBMetrics.minTouch + 8)
                        .background(
                            LinearGradient(
                                colors: flow.readyDeck == nil
                                    ? [.bbNavyHi, .bbNavy]
                                    : [.bbEmeraldHi, .bbEmerald, .bbEmeraldDeep],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: BBMetrics.controlRadius, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: BBMetrics.controlRadius, style: .continuous)
                                .stroke(Color.bbEspressoInk, lineWidth: 2.5)
                        )
                }
                .buttonStyle(.plain)
                .disabled(flow.readyDeck == nil)
                .accessibilityIdentifier("lockDeckButton")
            }
            .padding(BBMetrics.screenPadding)
        }
    }

    private func deckCard(_ bonker: BonkerDefinition) -> some View {
        let selected = flow.selectedDeck.contains(bonker.id)
        let bench = !selected && flow.selectedDeck.count >= 4
        return Button {
            flow.toggleDeckMember(bonker.id)
        } label: {
            VStack(spacing: 6) {
                BundleImage.image(named: bonker.name)
                    .resizable()
                    .scaledToFit()
                    .frame(height: 72)
                Text(bonker.name.uppercased())
                    .font(.bbDisplay(13))
                    .foregroundStyle(Color.bbEspressoInk)
                Text(bonker.shortRole)
                    .font(.bbUI(11, weight: .medium))
                    .foregroundStyle(Color.bbEspressoInkSoft)
                Text(selected ? "IN DECK" : "TAP TO ADD")
                    .font(.bbUI(10, weight: .bold))
                    .foregroundStyle(selected ? Color.bbEmeraldDeep : Color.bbNavy)
            }
            .padding(10)
            .frame(maxWidth: .infinity)
            .background(
                LinearGradient(
                    colors: [Color(bbHex: hexValue(bonker.cardBgTop)), Color(bbHex: hexValue(bonker.cardBgBottom))],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: BBMetrics.cardRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: BBMetrics.cardRadius, style: .continuous)
                    .stroke(selected ? Color.bbGold : Color.bbEspressoInk, lineWidth: selected ? 3.5 : 2)
            )
            .opacity(bench ? 0.45 : 1)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("deckCard-\(bonker.id.rawValue)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func hexValue(_ hex: String) -> UInt32 {
        UInt32(hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted), radix: 16) ?? 0xFFF3D6
    }
}

struct MatchChromeButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.bbDisplay(14))
            .foregroundStyle(Color.bbText)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 12)
            .frame(minHeight: BBMetrics.minTouch)
            .fixedSize(horizontal: true, vertical: false)
            .background(Color.bbNavy.opacity(configuration.isPressed ? 0.7 : 0.88))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Color.bbEspressoInk, lineWidth: 2)
            )
    }
}
