import SwiftUI

enum AppRoute: Hashable {
    case match
}

struct RootView: View {
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            HomeView {
                path.append(AppRoute.match)
            }
            .navigationDestination(for: AppRoute.self) { route in
                switch route {
                case .match:
                    MatchContainerView()
                }
            }
        }
        .tint(.bbGold)
    }
}

#Preview {
    RootView()
}
