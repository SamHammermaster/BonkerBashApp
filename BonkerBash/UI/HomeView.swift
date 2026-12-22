import SwiftUI

struct HomeView: View {
    @ObservedObject var store: GuestProfileStore
    var onPlay: () -> Void

    @State private var showDeck = false
    @State private var showSettings = false
    @State private var showHowToPlay = false
    @State private var showSparks = false
    @State private var dossierId: BonkerId?

    private var profile: PlayerProfile { store.profile }
    private var realmProgress: RealmProgress { RealmLadder.progress(for: profile.trophies) }

    var body: some View {
        ZStack {
            StorybookMatchBackdrop()

            VStack(spacing: 10) {
                topHud
                titleArt
                islandHero
                trophyProgress
                squadStrip
                Spacer(minLength: 4)
                battleButton
            }
            .padding(.horizontal, BBMetrics.screenPadding)
            .padding(.bottom, 12)

            if let dossierId {
                DossierPopup(bonkerId: dossierId) {
                    self.dossierId = nil
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showDeck) {
            DeckSheet(store: store, onClose: { showDeck = false }, onInspect: { id in
                dossierId = id
            })
            .presentationDetents([.large])
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheet(store: store, onClose: { showSettings = false })
        }
        .sheet(isPresented: $showHowToPlay) {
            HowToPlaySheet(onClose: { showHowToPlay = false })
        }
        .sheet(isPresented: $showSparks) {
            SparksSheet(profile: profile, onClose: { showSparks = false })
        }
        .onAppear {
            GameAudio.shared.setStage(.menu)
        }
    }

    private var topHud: some View {
        HStack(alignment: .center, spacing: 8) {
            Button {
                GameAudio.shared.play(.pop)
                showSettings = true
            } label: {
                HStack(spacing: 8) {
                    BonkerPortrait(id: avatarBonkerId, size: 52, selected: true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(profile.name)
                            .font(.bbDisplay(14))
                            .foregroundStyle(Color.bbText)
                            .lineLimit(1)
                        Text("Lv. \(profile.level)")
                            .font(.bbUI(11, weight: .semibold))
                            .foregroundStyle(Color.bbTextSoft)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("profileMedallion")
            .accessibilityLabel("Guest profile \(profile.name)")

            Spacer(minLength: 4)

            HomeStatPill(icon: "trophy.fill", value: "\(profile.trophies)", tint: .bbGold)
                .accessibilityIdentifier("trophiesPill")
                .accessibilityLabel("Trophies \(profile.trophies)")

            Button {
                GameAudio.shared.play(.pop)
                showSparks = true
            } label: {
                HomeStatPill(icon: "sparkle", value: "\(profile.sparks)", tint: .bbBlueHi)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("sparksPill")
            .accessibilityLabel("Sparks \(profile.sparks)")

            HomeIconButton(systemName: "questionmark", label: "How to Play") {
                GameAudio.shared.play(.pop)
                showHowToPlay = true
            }
            .accessibilityIdentifier("infoButton")

            HomeIconButton(systemName: "gearshape.fill", label: "Settings") {
                GameAudio.shared.play(.pop)
                showSettings = true
            }
            .accessibilityIdentifier("settingsButton")
        }
        .padding(.top, 4)
    }

    private var titleArt: some View {
        BundleImage.image(named: "bonkerbashtitle")
            .resizable()
            .scaledToFit()
            .frame(maxHeight: 108)
            .shadow(color: Color.bbEspressoInk.opacity(0.35), radius: 0, y: 3)
            .accessibilityLabel("Bonker Bash")
    }

    private var islandHero: some View {
        HomeDioramaView(
            squad: profile.squad.ids,
            reducedMotion: profile.settings.reducedMotion,
            onInspect: { dossierId = $0 }
        )
    }

    private var trophyProgress: some View {
        VStack(spacing: 6) {
            HStack {
                Text(realmProgress.current.name.uppercased())
                    .font(.bbDisplay(11))
                    .foregroundStyle(Color.bbText)
                Spacer()
                Text("\(profile.trophies) / \(realmProgress.next?.minTrophies ?? profile.trophies)")
                    .font(.bbUI(12, weight: .bold))
                    .foregroundStyle(Color.bbTextSoft)
                    .monospacedDigit()
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.bbHomePill)
                    Capsule()
                        .fill(
                            LinearGradient(colors: [.bbGoldHi, .bbGold, .bbGoldDeep], startPoint: .leading, endPoint: .trailing)
                        )
                        .frame(width: max(12, geo.size.width * CGFloat(realmProgress.progressPercent) / 100))
                }
                .overlay(Capsule().stroke(Color.bbEspressoInk, lineWidth: 2))
            }
            .frame(height: 16)
        }
        .padding(.horizontal, 4)
        .accessibilityIdentifier("trophyProgress")
    }

    private var squadStrip: some View {
        VStack(spacing: 8) {
            Text("YOUR SQUAD")
                .font(.bbDisplay(13))
                .foregroundStyle(Color.bbText)
            Button {
                GameAudio.shared.play(.pop)
                showDeck = true
            } label: {
                HStack(spacing: 12) {
                    ForEach(profile.squad.ids, id: \.self) { id in
                        BonkerPortrait(id: id, size: 62)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color.bbHomePanel.opacity(0.88))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(Color.bbEspressoInk, lineWidth: 2.5))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("squadStrip")
            .accessibilityLabel("Your squad, opens deck")
        }
    }

    private var battleButton: some View {
        Button(action: onPlay) {
            HStack(spacing: 10) {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 20, weight: .black))
                Text("PLAY NOW!")
            }
        }
        .buttonStyle(
            ChunkyButtonStyle(
                fillHi: .bbGoldHi,
                fill: .bbGold,
                fillDeep: .bbGoldDeep,
                lip: .bbGoldLip,
                foreground: Color.white
            )
        )
        .accessibilityIdentifier("playNowButton")
        .accessibilityLabel("Play Now")
    }

    private var avatarBonkerId: BonkerId {
        if case .bonker(let id) = profile.avatarChoice {
            return id
        }
        return .grumple
    }
}

#Preview {
    HomeView(store: GuestProfileStore(defaults: UserDefaults(suiteName: "preview.home")!), onPlay: {})
}
