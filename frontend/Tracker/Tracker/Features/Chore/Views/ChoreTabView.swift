import SwiftUI

struct ChoreTabView: View {
    @Environment(\.container) private var container
    @State private var router = ChoreRouter()

    var body: some View {
        NavigationStack(path: $router.path) {
            ChoreListView(viewModel: ChoreListViewModel(repository: container.choreRepository, householdRepository: container.householdRepository))
                .navigationDestination(for: ChoreRoute.self) { route in
                    switch route {
                    case .detail(let choreId):
                        ChoreDetailView(viewModel: ChoreDetailViewModel(choreId: choreId,
                            repository: container.choreRepository, householdRepository: container.householdRepository))
                    }
                }
        }
        .environment(router)
    }
}

#Preview {
    ChoreTabView()
        .environment(\.container, DependencyContainer.mock())
        .environment(AppState())
}
