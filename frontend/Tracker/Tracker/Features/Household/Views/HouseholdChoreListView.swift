import SwiftUI

/// Every chore of one household, most urgent first. Opened from "See all" on the household screen.
struct HouseholdChoreListView: View {
    let viewModel: HouseholdDetailViewModel
    @Environment(AppState.self) private var appState
    @Environment(\.container) private var container
    @State private var editing: ChoreResponse?
    @State private var deleting: ChoreResponse?

    var body: some View {
        let permissions = viewModel.household?.me.householdRole.permissions ?? []
        List {
            ForEach(viewModel.sortedChores()) { chore in
                NavigationLink(value: HouseholdRoute.choreDetail(chore.id)) {
                    ChoreRow(chore: chore, isActing: viewModel.acting.contains(chore.id))
                }
                .choreRowActions(ChoreRowPermissions(chore: chore, permissions: permissions),
                                 isEnabled: appState.isOnline && !viewModel.acting.contains(chore.id),
                                 onQuickAction: { Task { await viewModel.act(on: chore) } },
                                 onEdit: { editing = chore },
                                 onDelete: { deleting = chore })
            }
        }
        .animation(.default, value: viewModel.chores.map(\.id))
        .navigationTitle("Chores")
        .smoothScrollEdges()
        .overlay {
            if viewModel.chores.isEmpty {
                if viewModel.isLoadingChores {
                    ProgressView()
                } else {
                    ContentUnavailableView("No chores yet", systemImage: "checklist",
                                           description: Text("Chores created in this household will show up here."))
                }
            }
        }
        .sensoryFeedback(.success, trigger: viewModel.successCount)
        .choreMutations(editing: $editing, deleting: $deleting,
                        household: { _ in
                            guard let household = viewModel.household else { throw CancellationError() }
                            return household
                        },
                        onDelete: { chore in
                            if await viewModel.delete(chore) { container.serverEvents.choresChanged(chore.id) }
                        },
                        onChange: { Task { await viewModel.loadChores() } })
        .alert("Unable to update chore", isPresented: Binding(
            get: { viewModel.actionErrorMessage != nil },
            set: { if !$0 { viewModel.actionErrorMessage = nil } }
        )) {
            Button("common.ok", role: .cancel) {}
        } message: {
            Text(viewModel.actionErrorMessage ?? "")
        }
        .refreshable { await viewModel.loadChores() }
        .task(id: container.serverEvents.choreRevision) { await viewModel.loadChores() }
    }
}

#Preview {
    NavigationStack {
        HouseholdChoreListView(viewModel: HouseholdDetailViewModel(
            householdId: PreviewHouseholdRepository.mockedData[0].id,
            householdRepository: PreviewHouseholdRepository(),
            choreRepository: PreviewChoreRepository()
        ))
    }
    .environment(AppState())
    .environment(\.container, DependencyContainer.mock())
}
