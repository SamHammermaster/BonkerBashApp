import SwiftUI

struct HowToPlaySheet: View {
    var onClose: () -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                HomeSkyBackdrop()
                ScrollView {
                    VStack(spacing: 12) {
                        stepCard(number: "1", title: "Pick 4 Bonkers", body: "Choose 4 of the 5 classes to bring into the match.")
                        stepCard(number: "2", title: "Pick Your Map Half", body: "Select 1 of 3 arena halves. Both sides stitch at the center.")
                        stepCard(number: "3", title: "Deploy & Bash", body: "Place squads, draw paths around cover, and bonk. First to 4 wins.")

                        StorybookPanel {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("REALM LADDER")
                                    .font(.bbDisplay(12))
                                    .foregroundStyle(Color.bbEspressoInk)
                                ForEach(RealmLadder.all, id: \.id) { realm in
                                    HStack(spacing: 10) {
                                        Circle()
                                            .fill(Color(bbHexString: realm.accentHex))
                                            .frame(width: 12, height: 12)
                                            .overlay(Circle().stroke(Color.bbEspressoInk, lineWidth: 1))
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(realm.name)
                                                .font(.bbUI(14, weight: .bold))
                                                .foregroundStyle(Color.bbEspressoInk)
                                            Text(realm.available ? "\(realm.minTrophies)+ trophies" : "Coming later · \(realm.minTrophies)+")
                                                .font(.bbUI(12, weight: .medium))
                                                .foregroundStyle(Color.bbEspressoInkSoft)
                                        }
                                        Spacer()
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        Button("GOT IT", action: onClose)
                            .buttonStyle(
                                ChunkyButtonStyle(
                                    fillHi: .bbEmeraldHi,
                                    fill: .bbEmerald,
                                    fillDeep: .bbEmeraldDeep,
                                    lip: .bbEmeraldLip
                                )
                            )
                    }
                    .padding(BBMetrics.screenPadding)
                }
            }
            .navigationTitle("How to Play")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", action: onClose)
                        .foregroundStyle(Color.bbText)
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
        }
        .accessibilityIdentifier("howToPlaySheet")
    }

    private func stepCard(number: String, title: String, body: String) -> some View {
        StorybookPanel {
            HStack(alignment: .top, spacing: 12) {
                Text(number)
                    .font(.bbDisplay(18))
                    .foregroundStyle(Color.bbEspressoInk)
                    .frame(width: 36, height: 36)
                    .background(Color.bbGold)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Color.bbEspressoInk, lineWidth: 2))
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.bbDisplay(16))
                        .foregroundStyle(Color.bbEspressoInk)
                    Text(body)
                        .font(.bbUI(13, weight: .medium))
                        .foregroundStyle(Color.bbEspressoInkSoft)
                }
                Spacer(minLength: 0)
            }
        }
    }
}
