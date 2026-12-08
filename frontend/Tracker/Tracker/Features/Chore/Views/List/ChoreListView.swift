import SwiftUI

/// The Chores tab: the current user's chores grouped by urgency, with links to statistics, management and history.
struct ChoreListView: View {
    @State var viewModel: ChoreListViewModel
    @Environment(AppState.self) private var appState
    @Environment(\.container) private var container
    @State private var editing: ChoreResponse?
    @State private var deleting: ChoreResponse?

    /// The most chores a section shows here. Longer sections end in a link to the full section.
    static let maxChoresPerSection = 5

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { clock in
            let groups = viewModel.sections(now: clock.date, userId: appState.currentUserId)
            List {
                ForEach(groups, id: \.section) { group in
                    Section {
                        ForEach(Array(group.items.prefix(Self.maxChoresPerSection))) { chore in
                            ChoreListRow(chore: chore, section: group.section, viewModel: viewModel,
                                         editing: $editing, deleting: $deleting)
                        }
                        if group.items.count > Self.maxChoresPerSection {
                            NavigationLink(value: ChoreListRoute.section(group.section)) {
                                Text("Show \(group.items.count - Self.maxChoresPerSection) more")
                                    .foregroundStyle(.tint)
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
                    ChoreListEmptyState(hasChores: !viewModel.chores.isEmpty,
                                        isLoading: viewModel.isLoading, hasError: viewModel.errorMessage != nil)
                }
            }
        }
        .navigationDestination(for: ChoreListRoute.self) { route in
            switch route {
            case .section(let section): ChoreSectionListView(viewModel: viewModel, section: section)
            case .statistics:
                ChoreStatisticsView(households: viewModel.households, preferredHousehold: appState.selectedHouseholdId,
                                    repository: container.choreRepository)
            case .management: ChoreManagementView(viewModel: viewModel)
            case .history: ChoreCompletionHistoryView(fetch: viewModel.history(page:))
            }
        }
        .navigationTitle("tab.name.chores")
        .smoothScrollEdges(includingBottom: true)
        .toolbar { moreMenu }
        .task(id: viewModel.token) { await viewModel.load() }
        .onChange(of: appState.selectedTab) { _, tab in
            if tab == .chores { Task { await viewModel.load() } }
        }
        .refreshable { await viewModel.load(force: true) }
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

    private var moreMenu: some View {
        Menu {
            NavigationLink(value: ChoreListRoute.statistics) {
                Label("Chore statistics", systemImage: "chart.bar.xaxis")
            }
            NavigationLink(value: ChoreListRoute.management) {
                Label("Manage chores", systemImage: "slider.horizontal.3")
            }
            NavigationLink(value: ChoreListRoute.history) {
                Label("Completion history", systemImage: "clock")
            }
        } label: {
            Label("More", systemImage: "ellipsis")
        }
    }

    private var isShowingError: Binding<Bool> {
        Binding(get: { viewModel.errorMessage != nil }, set: { if !$0 { viewModel.errorMessage = nil } })
    }
}

#Preview {
    let state = AppState()
    let _ = state.isOnline = true
    ChoreTabView().environment(\.container, DependencyContainer.mock()).environment(state)
}
