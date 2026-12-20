import SwiftUI

struct SettingsSheet: View {
    @ObservedObject var store: GuestProfileStore
    var onClose: () -> Void

    @State private var draftName = ""
    @State private var confirmReset = false

    var body: some View {
        NavigationStack {
            ZStack {
                HomeSkyBackdrop()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        StorybookPanel {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("GUEST MODE")
                                    .font(.bbDisplay(14))
                                    .foregroundStyle(Color.bbEspressoInk)
                                Text("Progress stays on this device. Squad, trophies, sparks, and settings save locally.")
                                    .font(.bbUI(13, weight: .medium))
                                    .foregroundStyle(Color.bbEspressoInkSoft)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        StorybookPanel {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("NAME")
                                    .font(.bbDisplay(12))
                                    .foregroundStyle(Color.bbEspressoInk)
                                TextField("Guest", text: $draftName)
                                    .font(.bbUI(16, weight: .semibold))
                                    .foregroundStyle(Color.bbEspressoInk)
                                    .padding(10)
                                    .background(Color.white.opacity(0.7))
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .stroke(Color.bbEspressoInk, lineWidth: 2)
                                    )
                                    .onChange(of: draftName) { _, next in
                                        if next.count > ProfileStore.maxDisplayNameLength {
                                            draftName = String(next.prefix(ProfileStore.maxDisplayNameLength))
                                        }
                                    }
                                    .accessibilityIdentifier("settingsNameField")

                                Text("AVATAR")
                                    .font(.bbDisplay(12))
                                    .foregroundStyle(Color.bbEspressoInk)
                                    .padding(.top, 4)
                                HStack(spacing: 8) {
                                    ForEach(BonkerId.allCases, id: \.self) { id in
                                        Button {
                                            store.updateAvatar(.bonker(id))
                                        } label: {
                                            BonkerPortrait(
                                                id: id,
                                                size: 48,
                                                selected: store.profile.avatarChoice == .bonker(id)
                                            )
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        StorybookPanel {
                            VStack(spacing: 12) {
                                toggleRow(
                                    title: "Sound",
                                    subtitle: "Menu music, battle music, and hit sounds",
                                    isOn: store.profile.settings.soundEnabled
                                ) {
                                    store.setSoundEnabled(!store.profile.settings.soundEnabled)
                                }
                                toggleRow(
                                    title: "Reduced Motion",
                                    subtitle: "Cuts non-essential juice on Home and in battle",
                                    isOn: store.profile.settings.reducedMotion
                                ) {
                                    store.setReducedMotion(!store.profile.settings.reducedMotion)
                                }
                            }
                        }

                        Button("RESET GUEST") {
                            confirmReset = true
                        }
                        .buttonStyle(
                            ChunkyButtonStyle(
                                fillHi: .bbRedHi,
                                fill: .bbRed,
                                fillDeep: .bbRedDeep,
                                lip: Color(bbHex: 0x7A1010),
                                foreground: .white
                            )
                        )
                        .accessibilityIdentifier("resetGuestButton")
                    }
                    .padding(BBMetrics.screenPadding)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        store.updateName(draftName)
                        onClose()
                    }
                    .foregroundStyle(Color.bbText)
                    .accessibilityIdentifier("settingsDoneButton")
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
            .alert("Reset guest profile?", isPresented: $confirmReset) {
                Button("Reset", role: .destructive) {
                    store.resetGuestProfile()
                    draftName = store.profile.name
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Squad, trophies, sparks, and settings return to defaults.")
            }
        }
        .onAppear {
            draftName = store.profile.name
        }
        .accessibilityIdentifier("settingsSheet")
    }

    private func toggleRow(title: String, subtitle: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.bbUI(15, weight: .bold))
                    .foregroundStyle(Color.bbEspressoInk)
                Text(subtitle)
                    .font(.bbUI(12, weight: .medium))
                    .foregroundStyle(Color.bbEspressoInkSoft)
            }
            Spacer()
            Button(action: action) {
                Text(isOn ? "ON" : "OFF")
                    .font(.bbDisplay(12))
                    .foregroundStyle(isOn ? Color.bbEspressoInk : Color.bbText)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 36)
                    .background(isOn ? Color.bbGold : Color.bbHomePill)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Color.bbEspressoInk, lineWidth: 2))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(title) \(isOn ? "on" : "off")")
        }
    }
}
