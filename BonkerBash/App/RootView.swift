import SwiftUI

enum AppRoute: Hashable {
    case match
}

struct RootView: View {
    @State private var path = NavigationPath()
    @StateObject private var store = GuestProfileStore()

    var body: some View {
        NavigationStack(path: $path) {
            HomeView(store: store) {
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
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("-bbEscalationSmoke"), path.isEmpty {
                path.append(AppRoute.match)
            }
        }
    }
}

#Preview {
    RootView()
}
