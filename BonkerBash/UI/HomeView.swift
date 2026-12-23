import SwiftUI

struct HomeView: View {
    @ObservedObject var store: GuestProfileStore
    var onPlay: () -> Void

    @State private var showSettings = false
    @State private var showHowToPlay = false
    @State private var showSparks = false
    @State private var titleBob = false

    private var profile: PlayerProfile { store.profile }
    private var realmProgress: RealmProgress { RealmLadder.progress(for: profile.trophies) }

    var body: some View {
        ZStack {
            HomeSkyBackdrop()

            VStack(spacing: 0) {
                topHud
                    .padding(.top, 6)

                Spacer(minLength: 12)

                landingHero

                Spacer(minLength: 16)

                trophyProgress
                    .padding(.bottom, 18)

                playButton
                    .padding(.bottom, 10)

                secondaryRow
                    .padding(.bottom, 8)
            }
            .padding(.horizontal, BBMetrics.screenPadding)
        }
        .toolbar(.hidden, for: .navigationBar)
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
            guard !profile.settings.reducedMotion else { return }
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
                titleBob = true
            }
        }
    }

    private var topHud: some View {
        HStack(alignment: .center, spacing: 8) {
            Button {
                GameAudio.shared.play(.pop)
                showSettings = true
            } label: {
                HStack(spacing: 8) {
                    BonkerPortrait(id: avatarBonkerId, size: 46, selected: true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(profile.name)
                            .font(.bbDisplay(13))
                            .foregroundStyle(Color.bbText)
                            .lineLimit(1)
                        Text("Lv. \(profile.level)")
                            .font(.bbUI(11, weight: .semibold))
                            .foregroundStyle(Color.bbGoldHi)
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

            HomeIconButton(systemName: "gearshape.fill", label: "Settings") {
                GameAudio.shared.play(.pop)
                showSettings = true
            }
            .accessibilityIdentifier("settingsButton")
        }
    }

    private var landingHero: some View {
        VStack(spacing: 14) {
            BundleImage.image(named: "bonkerbashtitle")
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 132)
                .shadow(color: Color.bbEspressoInk.opacity(0.45), radius: 0, y: 4)
                .offset(y: titleBob ? -5 : 3)
                .accessibilityLabel("Bonker Bash")

            Text("PLACE  ·  PATH  ·  BONK")
                .font(.bbDisplay(13))
                .tracking(2.4)
                .foregroundStyle(Color.bbGoldHi)
                .padding(.horizontal, 16)
                .padding(.vertical, 7)
                .background(Color.bbHomePill.opacity(0.88))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(Color.bbEspressoInk, lineWidth: 2))

            Text("Draft a squad, lock an arena, and outplay the rival across nine rounds.")
                .font(.bbUI(15, weight: .medium))
                .foregroundStyle(Color.bbText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 18)
        }
    }

    private var trophyProgress: some View {
        VStack(spacing: 8) {
            HStack {
                Text(realmProgress.current.name.uppercased())
                    .font(.bbDisplay(12))
                    .foregroundStyle(Color.bbText)
                Spacer()
                Text("\(profile.trophies) / \(realmProgress.next?.minTrophies ?? profile.trophies)")
                    .font(.bbUI(12, weight: .bold))
                    .foregroundStyle(Color.bbGoldHi)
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
        .padding(.horizontal, 6)
        .accessibilityIdentifier("trophyProgress")
    }

    private var playButton: some View {
        Button(action: onPlay) {
            HStack(spacing: 10) {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 22, weight: .black))
                Text("PLAY NOW")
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

    private var secondaryRow: some View {
        HStack(spacing: 10) {
            Button {
                GameAudio.shared.play(.pop)
                showHowToPlay = true
            } label: {
                Text("HOW TO PLAY")
                    .font(.bbDisplay(12))
                    .foregroundStyle(Color.bbText)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: BBMetrics.minTouch)
                    .background(Color.bbHomePill.opacity(0.9))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.bbEspressoInk, lineWidth: 2)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("infoButton")
        }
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
