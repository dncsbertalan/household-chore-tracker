import SwiftUI

/// All chores grouped by household, with a menu to create a new chore in a household the user may add to.
struct ChoreManagementView: View {
    let viewModel: ChoreListViewModel
    @Environment(AppState.self) private var appState
    @Environment(\.container) private var container
    @State private var creationHousehold: HouseholdResponse?
    @State private var isOpeningForm = false

    var body: some View {
        List {
            ForEach(viewModel.groups) { group in
                Section(group.name ?? "") {
                    ForEach(group.chores) { chore in
                        NavigationLink(chore.title, value: ChoreRoute.detail(chore.id))
                    }
                }
            }
        }
        .navigationTitle("Manage chores")
        .task(id: container.serverEvents.choreRevision) { await viewModel.load(revision: container.serverEvents.choreRevision) }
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
                CreateChoreView(viewModel: CreateChoreViewModel(household: household, repository: container.choreRepository),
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
