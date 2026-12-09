import SwiftUI

struct ChoreTabView: View {
    @Environment(\.container) private var container
    @Environment(AppState.self) private var appState
    @State private var router = ChoreRouter()

    var body: some View {
        NavigationStack(path: $router.path) {
            ChoreListView(viewModel: ChoreListViewModel(store: container.store, repository: container.choreRepository,
                                                        offline: container.offlineChoreActions))
                .navigationDestination(for: ChoreRoute.self) { route in
                    switch route {
                    case .notification(let choreId, let approval, let request):
                        ChoreDetailView(viewModel: detailViewModel(choreId), requestedApproval: approval)
                            .id(request)
                    case .detail(let choreId):
                        ChoreDetailView(viewModel: detailViewModel(choreId))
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

    private func detailViewModel(_ choreId: UUID) -> ChoreDetailViewModel {
        ChoreDetailViewModel(choreId: choreId, store: container.store, repository: container.choreRepository,
                             offline: container.offlineChoreActions)
    }
}

#Preview {
    ChoreTabView()
        .environment(\.container, DependencyContainer.mock())
        .environment(AppState())
}
