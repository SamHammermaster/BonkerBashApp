import SwiftUI

enum AppRoute: Hashable {
    case match
}

struct RootView: View {
    @State private var path = NavigationPath()
    @StateObject private var store = GuestProfileStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack(path: $path) {
            HomeView(store: store) {
                GameAudio.shared.unlock()
                GameAudio.shared.play(.confirm)
                path.append(AppRoute.match)
            }
            .navigationDestination(for: AppRoute.self) { route in
                switch route {
                case .match:
                    MatchContainerView(store: store)
                }
            }
        }
        .tint(.bbGold)
        .simultaneousGesture(TapGesture().onEnded {
            GameAudio.shared.unlock()
        })
        .onAppear {
            GameAudio.shared.configure(soundEnabled: store.profile.settings.soundEnabled)
            GameAudio.shared.setStage(.menu)
            let args = ProcessInfo.processInfo.arguments
            if path.isEmpty, args.contains("-bbEscalationSmoke") || args.contains("-bbFullMatchSmoke") || args.contains("-bbCombatSmoke") {
                path.append(AppRoute.match)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                GameAudio.shared.resumeFromBackground()
            } else {
                GameAudio.shared.pauseForBackground()
            }
        }
    }
}

#Preview {
    RootView()
}
