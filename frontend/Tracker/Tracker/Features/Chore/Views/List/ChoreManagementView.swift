import SwiftUI

/// All chores grouped by household, with a menu to create a new chore in a household the user may add to.
struct ChoreManagementView: View {
    let viewModel: ChoreListViewModel
    @Environment(AppState.self) private var appState
    @Environment(\.container) private var container
    @State private var creationHousehold: HouseholdResponse?
    @State private var isOpeningForm = false
    @State private var editing: ChoreResponse?
    @State private var deleting: ChoreResponse?

    var body: some View {
        List {
            ForEach(viewModel.groups) { group in
                Section {
                    ForEach(group.chores) { chore in
                        NavigationLink(value: ChoreRoute.detail(chore.id)) {
                            ChoreRow(chore: chore, isActing: viewModel.acting.contains(chore.id))
                        }
                        .choreRowActions(ChoreRowPermissions(chore: chore,
                                                             permissions: viewModel.permissions(for: chore, userId: appState.currentUserId)),
                                         isEnabled: !viewModel.acting.contains(chore.id), isOnline: appState.isOnline,
                                         onQuickAction: { Task { await viewModel.act(on: chore) } },
                                         onEdit: { editing = chore },
                                         onDelete: { deleting = chore })
                    }
                } header: {
                    Label(group.name ?? "", systemImage: "house")
                } footer: {
                    Text("\(group.chores.count) chores, including finished and on-demand ones.")
                }
            }
        }
        .listSectionSpacing(Theme.Spacing.xl)
        .overlay {
            if viewModel.chores.isEmpty && !viewModel.isLoading {
                ContentUnavailableView("No chores yet", systemImage: "checklist",
                                       description: eligibleHouseholds.isEmpty
                                           ? Text("Chores created in your households will show up here.")
                                           : Text("Tap + to create a chore in one of your households."))
            }
        }
        .choreMutations(editing: $editing, deleting: $deleting, household: viewModel.household(_:),
                        onDelete: { chore in
                            if await viewModel.delete(chore) { container.serverEvents.choresChanged(chore.id) }
                        },
                        onChange: { Task { await viewModel.load() } })
        .navigationTitle("Manage chores")
        .navigationBarTitleDisplayMode(.inline)
        .smoothScrollEdges()
        .task(id: viewModel.token) { await viewModel.load() }
        .toolbar {
            if !eligibleHouseholds.isEmpty {
                Menu {
                    ForEach(eligibleHouseholds) { household in
                        Button(household.name) { Task { await openForm(in: household) } }
                    }
                } label: {
                    Label("Create chore", systemImage: "plus")
                }
                .disabled(isOpeningForm)
            }
        }
        .sheet(item: $creationHousehold) { household in
            NavigationStack {
                CreateChoreView(viewModel: CreateChoreViewModel(household: household, repository: container.choreRepository,
                                                                offline: container.offlineChoreActions),
                                showsCancel: true,
                                onCreated: {
                                    creationHousehold = nil
                                    Task { await viewModel.load() }
                                })
            }
        }
    }

    /// Households where the current user's role allows creating chores.
    private var eligibleHouseholds: [HouseholdSummaryResponse] {
        viewModel.households.filter { household in
            household.members.contains { $0.userId == appState.currentUserId && $0.householdRole.permissions.contains(.choreCreate) }
        }
    }

    /// The form needs the full household (members and roles), so it is fetched before opening.
    private func openForm(in household: HouseholdSummaryResponse) async {
        isOpeningForm = true
        defer { isOpeningForm = false }
        do { creationHousehold = try await container.householdRepository.get(householdId: household.id) }
        catch { viewModel.errorMessage = error.localizedDescription }
    }
}
