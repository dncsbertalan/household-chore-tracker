import SwiftUI

struct ChoreTabView: View {
    @Environment(\.container) private var container
    @Environment(AppState.self) private var appState
    @State private var router = ChoreRouter()

    var body: some View {
        NavigationStack(path: $router.path) {
            ChoreListView(viewModel: ChoreListViewModel(repository: container.choreRepository, householdRepository: container.householdRepository))
                .navigationDestination(for: ChoreRoute.self) { route in
                    switch route {
                    case .notification(let choreId, let approval, let request):
                        ChoreDetailView(viewModel: ChoreDetailViewModel(choreId: choreId,
                            repository: container.choreRepository, householdRepository: container.householdRepository),
                                        requestedApproval: approval)
                            .id(request)
                    case .detail(let choreId):
                        ChoreDetailView(viewModel: ChoreDetailViewModel(choreId: choreId,
                            repository: container.choreRepository, householdRepository: container.householdRepository))
                    }
                }
        }
        .onChange(of: appState.notificationDestination, initial: true) {
            guard case .chore(let id, let approval) = appState.notificationDestination else { return }
            router.path = NavigationPath()
            router.navigate(to: .notification(choreId: id, approval: approval, request: UUID()))
            appState.notificationDestination = nil
        }
        .environment(router)
    }
}

#Preview {
    ChoreTabView()
        .environment(\.container, DependencyContainer.mock())
        .environment(AppState())
}
