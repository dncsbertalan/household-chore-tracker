import SwiftUI

/// The Chores tab: chores grouped by urgency, with filters and links to statistics, management and history.
struct ChoreListView: View {
    @State var viewModel: ChoreListViewModel
    @Environment(AppState.self) private var appState
    @Environment(\.container) private var container
    @State private var showsAllUpcoming = false
    @State private var editing: ChoreResponse?
    @State private var deleting: ChoreResponse?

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
                            row(chore, section: group.section)
                        }
                        if isCollapsed && group.items.count > collapsedUpcomingCount {
                            Button("Show \(group.items.count - collapsedUpcomingCount) more") {
                                withAnimation { showsAllUpcoming = true }
                            }
                        }
                    } header: {
                        ChoreSectionHeader(section: group.section, count: group.items.count)
                    } footer: {
                        if let hint = group.section.hint { Text(hint) }
                    }
                }
                if !groups.isEmpty {
                    Section {} footer: {
                        Label("Swipe left on a chore, or touch and hold it, to complete, edit or delete it.",
                              systemImage: "hand.draw")
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .listSectionSpacing(Theme.Spacing.xl)
            .animation(.default, value: viewModel.chores.map(\.id))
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
        .choreMutations(editing: $editing, deleting: $deleting, household: viewModel.household(_:),
                        onDelete: { chore in
                            if await viewModel.delete(chore) { container.serverEvents.choresChanged(chore.id) }
                        },
                        onChange: { Task { await viewModel.load() } })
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

    private func row(_ chore: ChoreResponse, section: ChoreSection) -> some View {
        let permissions = ChoreRowPermissions(chore: chore, permissions: viewModel.permissions(for: chore, userId: appState.currentUserId))
        return NavigationLink(value: ChoreRoute.detail(chore.id)) {
            ChoreRow(chore: chore, section: section, householdName: householdName(for: chore),
                     isActing: viewModel.acting.contains(chore.id))
        }
        .choreRowActions(permissions, isEnabled: appState.isOnline && !viewModel.acting.contains(chore.id),
                         onQuickAction: { Task { await viewModel.act(on: chore) } },
                         onEdit: { editing = chore },
                         onDelete: { deleting = chore })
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
