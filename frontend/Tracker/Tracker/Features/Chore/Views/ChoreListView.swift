import SwiftUI

struct ChoreListView: View {
    @State var viewModel: ChoreListViewModel
    @Environment(AppState.self) private var appState
    @Environment(\.container) private var container
    @State private var expanded = false
    @State private var creationHousehold: HouseholdResponse?
    @State private var openingForm = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { clock in
            let groups = viewModel.sections(now: clock.date, userId: appState.currentUserId)
            List {
                ForEach(groups, id: \.section) { group in
                    Section {
                        let limited = group.section == .upcoming && !expanded
                        ForEach(Array(group.items.prefix(limited ? 5 : group.items.count))) { chore in
                            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                                NavigationLink(value: ChoreRoute.detail(chore.id)) {
                                    VStack(alignment: .leading) {
                                        ChoreListItemView(chore: chore, section: group.section)
                                        if viewModel.households.count > 1, let household = viewModel.households.first(where: { $0.id == chore.householdId }) {
                                            Label(household.name, systemImage: "house").font(.caption).foregroundStyle(.secondary)
                                        }
                                    }
                                }
                                if chore.actions?.canCreateOccurrence == true || chore.actions?.canComplete == true {
                                    Button {
                                        Task { await viewModel.act(on: chore) }
                                    } label: {
                                        if chore.actions?.canCreateOccurrence == true { Label("Start", systemImage: "play.fill") }
                                        else { Label("Complete chore", systemImage: "checkmark") }
                                    }
                                    .buttonStyle(.bordered).controlSize(.small)
                                    .disabled(viewModel.acting.contains(chore.id) || !appState.isOnline)
                                }
                            }
                        }
                        if limited && group.items.count > 5 {
                            Button("Show all upcoming") { expanded = true }
                        }
                    } header: { Label(LocalizedStringKey(group.section.rawValue), systemImage: group.section.symbol) }
                }
            }
            .overlay {
                if groups.isEmpty {
                    if viewModel.isLoading && viewModel.chores.isEmpty { ProgressView() }
                    else if viewModel.errorMessage != nil && viewModel.chores.isEmpty {
                        ContentUnavailableView("Unable to load chores", systemImage: "wifi.exclamationmark")
                    } else {
                        ContentUnavailableView(emptyTitle, systemImage: "checkmark.circle")
                    }
                }
            }
        }
        .navigationTitle("tab.name.chores")
        .toolbar {
            Menu {
                Picker("Filter", selection: $viewModel.filter) {
                    ForEach(ChoreListViewModel.Filter.allCases, id: \.self) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
                }
            } label: { Label(LocalizedStringKey(viewModel.filter.rawValue), systemImage: "line.3.horizontal.decrease.circle") }
            Menu {
                NavigationLink { management } label: { Label("Manage chores", systemImage: "slider.horizontal.3") }
                NavigationLink { ChoreHistoryView(model: viewModel) } label: { Label("Completion history", systemImage: "clock") }
            } label: { Label("More", systemImage: "ellipsis.circle") }
        }
        .task(id: container.serverEvents.choreRevision) { await viewModel.load(revision: container.serverEvents.choreRevision) }
        .onChange(of: appState.selectedTab) { _, tab in
            if tab == .chores { Task { await viewModel.load() } }
        }
        .refreshable { await viewModel.load(refreshHouseholds: true) }
        .safeAreaInset(edge: .bottom) {
            if !appState.isOnline && !viewModel.chores.isEmpty {
                Label("Offline · Showing saved chores", systemImage: "wifi.slash")
                    .font(.footnote).foregroundStyle(.secondary).padding(8)
                    .background(.regularMaterial, in: Capsule())
            }
        }
        .sensoryFeedback(.success, trigger: viewModel.successCount)
        .alert("Unable to update chores", isPresented: Binding(get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } })) {
            Button("Refresh") { Task { await viewModel.load() } }
            Button("common.ok", role: .cancel) {}
        } message: { Text(viewModel.errorMessage ?? "") }
    }

    private var emptyTitle: LocalizedStringKey {
        switch viewModel.filter {
        case .mine: "No assigned chores"
        case .approvals: "No chores awaiting approval"
        case .unassigned: "No unassigned chores"
        case .all: viewModel.chores.isEmpty ? "No chores yet" : "All caught up"
        }
    }

    private var management: some View {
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
            let eligible = viewModel.households.filter { household in
                household.members.contains { $0.userId == appState.currentUserId && $0.householdRole.permissions.contains(.choreCreate) }
            }
            if !eligible.isEmpty {
                Menu {
                    ForEach(eligible) { household in
                        Button(household.name) {
                            Task {
                                openingForm = true
                                defer { openingForm = false }
                                do { creationHousehold = try await container.householdRepository.get(householdId: household.id) }
                                catch { viewModel.errorMessage = error.localizedDescription }
                            }
                        }
                    }
                } label: { Label("Create chore", systemImage: "plus") }.disabled(openingForm)
            }
        }
        .sheet(item: $creationHousehold) { household in
            NavigationStack {
                CreateChoreView(viewModel: CreateChoreViewModel(household: household, repository: container.choreRepository),
                                showsCancel: true, onCreated: {
                                    creationHousehold = nil
                                    Task { await viewModel.load() }
                                })
            }
        }
    }
}

private struct ChoreHistoryView: View {
    let model: ChoreListViewModel
    @State private var entries: [ChoreHistoryEntry] = []
    @State private var page = 0
    @State private var more = true
    @State private var loading = false
    @State private var error: String?

    var body: some View {
        List {
            ForEach(entries) { entry in
                NavigationLink(value: ChoreRoute.detail(entry.choreId)) {
                    VStack(alignment: .leading) {
                        Text(entry.title).font(.headline)
                        Text(entry.submittedAt.formatted()).font(.subheadline)
                        Text(entry.memberName).foregroundStyle(.secondary)
                    }
                }
            }
            if loading { ProgressView() }
            if let error { Text(error).foregroundStyle(.secondary) }
            if more && !loading { Button("Load more") { Task { await load() } } }
        }
        .overlay {
            if entries.isEmpty && !more { ContentUnavailableView("No completions yet", systemImage: "clock") }
        }
        .navigationTitle("Completion history")
        .task { if entries.isEmpty { await load() } }
    }

    private func load() async {
        guard more, !loading else { return }
        loading = true
        defer { loading = false }
        do {
            let batch = try await model.history(page: page)
            let seen = Set(entries.map(\.id))
            entries += batch.filter { !seen.contains($0.id) }
            page += 1
            more = batch.count == 50
            error = nil
        } catch { self.error = error.localizedDescription }
    }
}

#Preview {
    let state = AppState()
    let _ = state.isOnline = true
    ChoreTabView().environment(\.container, DependencyContainer.mock()).environment(state)
}
