import SwiftUI

/// The Chores tab: chores grouped by urgency, with filters and links to statistics, management and history.
struct ChoreListView: View {
    @State var viewModel: ChoreListViewModel
    @Environment(AppState.self) private var appState
    @Environment(\.container) private var container
    @State private var showsAllUpcoming = false

    /// The upcoming section is long-tailed, so it is collapsed to this many rows until expanded.
    private let collapsedUpcomingCount = 5

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { clock in
            let groups = viewModel.sections(now: clock.date, userId: appState.currentUserId)
            List {
                ForEach(groups, id: \.section) { group in
                    Section {
                        let isCollapsed = group.section == .upcoming && !showsAllUpcoming
                        ForEach(Array(group.items.prefix(isCollapsed ? collapsedUpcomingCount : group.items.count))) { chore in
                            ChoreListRow(chore: chore, section: group.section, householdName: householdName(for: chore),
                                         isActing: viewModel.acting.contains(chore.id), isOnline: appState.isOnline) {
                                Task { await viewModel.act(on: chore) }
                            }
                        }
                        if isCollapsed && group.items.count > collapsedUpcomingCount {
                            Button("Show all upcoming") { showsAllUpcoming = true }
                        }
                    } header: {
                        Label(LocalizedStringKey(group.section.rawValue), systemImage: group.section.symbol)
                    }
                }
            }
            .listSectionSpacing(Theme.Spacing.xxl)
            .overlay {
                if groups.isEmpty {
                    ChoreListEmptyState(filter: viewModel.filter, hasChores: !viewModel.chores.isEmpty,
                                        isLoading: viewModel.isLoading, hasError: viewModel.errorMessage != nil)
                }
            }
        }
        .navigationTitle("tab.name.chores")
        .toolbar {
            filterMenu
            moreMenu
        }
        .task(id: container.serverEvents.choreRevision) { await viewModel.load(revision: container.serverEvents.choreRevision) }
        .onChange(of: appState.selectedTab) { _, tab in
            if tab == .chores { Task { await viewModel.load() } }
        }
        .refreshable { await viewModel.load(refreshHouseholds: true) }
        .safeAreaInset(edge: .bottom) {
            if !appState.isOnline && !viewModel.chores.isEmpty {
                Label("Offline · Showing saved chores", systemImage: "wifi.slash")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(Theme.Spacing.sm)
                    .background(.regularMaterial, in: Capsule())
            }
        }
        .sensoryFeedback(.success, trigger: viewModel.successCount)
        .alert("Unable to update chores", isPresented: isShowingError) {
            Button("Refresh") { Task { await viewModel.load() } }
            Button("common.ok", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    private var filterMenu: some View {
        Menu {
            Picker("Filter", selection: $viewModel.filter) {
                ForEach(ChoreListViewModel.Filter.allCases, id: \.self) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
            }
        } label: {
            Label(LocalizedStringKey(viewModel.filter.rawValue), systemImage: "line.3.horizontal.decrease.circle")
        }
    }

    private var moreMenu: some View {
        Menu {
            NavigationLink {
                ChoreStatisticsView(households: viewModel.households, preferredHousehold: appState.selectedHouseholdId,
                                    repository: container.choreRepository)
            } label: { Label("Chore statistics", systemImage: "chart.bar.xaxis") }
            NavigationLink { ChoreManagementView(viewModel: viewModel) } label: {
                Label("Manage chores", systemImage: "slider.horizontal.3")
            }
            NavigationLink { ChoreCompletionHistoryView(fetch: viewModel.history(page:)) } label: {
                Label("Completion history", systemImage: "clock")
            }
        } label: {
            Label("More", systemImage: "ellipsis.circle")
        }
    }

    private var isShowingError: Binding<Bool> {
        Binding(get: { viewModel.errorMessage != nil }, set: { if !$0 { viewModel.errorMessage = nil } })
    }

    private func householdName(for chore: ChoreResponse) -> String? {
        guard viewModel.households.count > 1 else { return nil }
        return viewModel.households.first { $0.id == chore.householdId }?.name
    }
}

#Preview {
    let state = AppState()
    let _ = state.isOnline = true
    ChoreTabView().environment(\.container, DependencyContainer.mock()).environment(state)
}
