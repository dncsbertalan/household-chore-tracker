import SwiftUI

struct ChoreListView: View {
    @State private var viewModel: ChoreListViewModel
    @Environment(ChoreRouter.self) private var router
    @Environment(AppState.self) private var appState

    init(viewModel: ChoreListViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Theme.Spacing.lg) {
                ForEach(viewModel.groups) { group in
                    Section {
                        ForEach(group.chores) { chore in
                            Button { router.navigate(to: .detail(chore.id)) } label: {
                                ChoreListItemView(chore: chore)
                            }
                            .buttonStyle(.plain)
                        }
                    } header: {
                        Group {
                            if let name = group.name {
                                Text(name)
                            } else {
                                Text("tab.name.household")
                            }
                        }
                        .font(.title3.bold())
                        .accessibilityAddTraits(.isHeader)
                    }
                }
            }
            .padding()
        }
        .frame(maxWidth: .infinity)
        .navigationTitle("tab.name.chores")
        .scrollEdgeEffectStyle(.soft, for: .top)
        .overlay {
            if viewModel.chores.isEmpty {
                if viewModel.isLoading {
                    ProgressView()
                } else if viewModel.errorMessage == nil {
                    ContentUnavailableView("No assigned chores", systemImage: "checklist",
                        description: Text("Chores assigned to you across your households will appear here."))
                }
            }
        }
        .task { await viewModel.load() }
        .onChange(of: appState.selectedTab) { _, tab in
            if tab == .chores { Task { await viewModel.load() } }
        }
        .refreshable { await viewModel.load() }
        .alert("Unable to load chores", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("common.ok", role: .cancel) { viewModel.errorMessage = nil }
        } message: { Text(viewModel.errorMessage ?? "") }
    }
}

#Preview {
    NavigationStack {
        ChoreListView(viewModel: ChoreListViewModel(repository: PreviewChoreRepository(), householdRepository: PreviewHouseholdRepository()))
    }
    .environment(ChoreRouter())
    .environment(AppState())
}
