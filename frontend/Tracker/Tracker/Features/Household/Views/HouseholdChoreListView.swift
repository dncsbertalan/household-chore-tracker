import SwiftUI

/// Every chore of one household, opened from "See all" on the household screen.
/// "Active" groups the chores still to do like the Chores tab; "Done" lists finished chores by date, type or member.
struct HouseholdChoreListView: View {
    enum Tab: String, CaseIterable, Identifiable {
        case active = "Active", done = "Done"
        var id: Self { self }
    }

    @State private var viewModel: HouseholdDetailViewModel
    @Environment(AppState.self) private var appState
    @Environment(\.container) private var container
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var tab = Tab.active
    @State private var filter = HouseholdChoreFilter.all
    @AppStorage("householdDoneGrouping") private var grouping = HouseholdDoneGrouping.date
    @State private var editing: ChoreResponse?
    @State private var deleting: ChoreResponse?

    init(viewModel: HouseholdDetailViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { clock in
            List {
                if typeSize.isAccessibilitySize { tabPicker.pickerStyle(.menu) } else { tabPicker.pickerStyle(.segmented) }
                if filter != .all { activeFilterRow }
                switch tab {
                case .active: activeContent(now: clock.date)
                case .done: doneContent(now: clock.date)
                }
            }
            .listSectionSpacing(Theme.Spacing.xl)
            .animation(.default, value: viewModel.chores.map(\.id))
            .animation(.default, value: viewModel.completions.map(\.id))
            .overlay { emptyState(now: clock.date) }
        }
        .navigationTitle("Chores")
        .navigationBarTitleDisplayMode(.inline)
        .smoothScrollEdges()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { filterMenu }
            // Always present, so switching tabs doesn't make the buttons jump; grouping applies to the Done tab.
            ToolbarItem(placement: .topBarTrailing) { groupingMenu.disabled(tab != .done) }
        }
        .onChange(of: tab) { _, tab in
            if tab == .done && filter.isActiveOnly { filter = .all }
            if tab == .done && viewModel.completions.isEmpty { Task { await viewModel.loadCompletions() } }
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
        .refreshable {
            await viewModel.load(force: true)
            if tab == .done { await viewModel.loadCompletions() }
        }
        .task(id: viewModel.householdToken) { await viewModel.loadHousehold() }
        .task(id: viewModel.choresToken) {
            await viewModel.loadChores()
            // Finished chores change when something is approved; reload them if they were already fetched.
            if tab == .done || !viewModel.completions.isEmpty { await viewModel.loadCompletions() }
        }
    }

    // MARK: Active

    @ViewBuilder private func activeContent(now: Date) -> some View {
        let permissions = viewModel.household?.me.householdRole.permissions ?? []
        ForEach(viewModel.activeSections(filter: filter, now: now), id: \.section) { group in
            Section {
                ForEach(group.items) { chore in
                    NavigationLink(value: HouseholdRoute.choreDetail(chore.id)) {
                        ChoreRow(chore: chore, section: group.section, isActing: viewModel.acting.contains(chore.id))
                    }
                    .choreRowActions(ChoreRowPermissions(chore: chore, permissions: permissions),
                                     isEnabled: !viewModel.acting.contains(chore.id), isOnline: appState.isOnline,
                                     onQuickAction: { Task { await viewModel.act(on: chore) } },
                                     onEdit: { editing = chore },
                                     onDelete: { deleting = chore })
                }
            } header: {
                ChoreSectionHeader(section: group.section, count: group.items.count)
            } footer: {
                if let hint = group.section.hint { Text(hint) }
            }
        }
    }

    // MARK: Done

    @ViewBuilder private func doneContent(now: Date) -> some View {
        let entries = viewModel.completions.filter {
            HouseholdChoreGrouping.matches($0, filter: filter, me: viewModel.household?.me.id)
        }
        let existing = Set(viewModel.chores.map(\.id))
        ForEach(HouseholdChoreGrouping.doneGroups(entries, by: grouping, chores: viewModel.chores, now: now)) { group in
            Section {
                ForEach(group.items) { entry in
                    if existing.contains(entry.choreId) {
                        NavigationLink(value: HouseholdRoute.choreDetail(entry.choreId)) { doneRow(entry) }
                    } else {
                        doneRow(entry)
                    }
                }
            } header: {
                HStack {
                    Text(group.title)
                    Spacer()
                    Text(group.items.count, format: .number)
                        .monospacedDigit()
                        .accessibilityLabel("\(group.items.count) chores")
                }
            }
        }
        if !viewModel.completions.isEmpty && viewModel.hasMoreCompletions {
            Section {
                Button {
                    Task { await viewModel.loadCompletions(more: true) }
                } label: {
                    HStack {
                        Text("Load earlier")
                        Spacer()
                        if viewModel.isLoadingCompletions { ProgressView() }
                    }
                }
                .disabled(viewModel.isLoadingCompletions)
            }
        }
    }

    private func doneRow(_ entry: ChoreHistoryEntryResponse) -> some View {
        let member = viewModel.household?.members.first { $0.id == entry.memberId }
        let isLate = entry.dueAt.map { entry.submittedAt > $0 } ?? false
        return HStack(spacing: Theme.Spacing.md) {
            ChoreStatusTile(symbol: "checkmark", tint: Theme.Colors.success, isBusy: false)
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(entry.title).font(.headline).lineLimit(2)
                HStack(spacing: Theme.Spacing.xs) {
                    AvatarView(firstName: member?.firstName ?? entry.memberName, lastName: member?.lastName ?? "",
                               imageURL: member?.profileImageUrl, userID: member?.userId, size: Theme.AvatarSize.tiny)
                    Text(entry.memberName)
                    Text("·")
                    Text(entry.submittedAt, format: .dateTime.month(.abbreviated).day().hour().minute())
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
            Spacer(minLength: 0)
            if isLate { StatusBadge(title: "Late", tint: Theme.Colors.warning) }
        }
        .padding(.vertical, Theme.Spacing.xxs)
        .accessibilityElement(children: .combine)
    }

    // MARK: Controls

    private var tabPicker: some View {
        Picker("Show", selection: $tab) {
            ForEach(Tab.allCases) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
        }
        .accessibilityIdentifier("householdChoresTab")
    }

    /// Shows which filter is on, with a quick way to clear it.
    private var activeFilterRow: some View {
        HStack {
            Label(filterTitle(filter), systemImage: "line.3.horizontal.decrease")
                .foregroundStyle(.secondary)
            Spacer()
            Button("Clear") { filter = .all }
                .buttonStyle(.borderless)
        }
        .font(.subheadline)
    }

    private var filterMenu: some View {
        Menu {
            Picker("Filter", selection: $filter) {
                Text(filterTitle(.all)).tag(HouseholdChoreFilter.all)
                Text(filterTitle(.assignedToMe)).tag(HouseholdChoreFilter.assignedToMe)
                if tab == .active {
                    Text(filterTitle(.unassigned)).tag(HouseholdChoreFilter.unassigned)
                    Text(filterTitle(.awaitingApproval)).tag(HouseholdChoreFilter.awaitingApproval)
                }
            }
            let others = viewModel.household.map { household in household.members.filter { $0.id != household.me.id } } ?? []
            if !others.isEmpty {
                Picker("Member", selection: $filter) {
                    ForEach(others) { member in
                        Text(member.nickname ?? "\(member.firstName) \(member.lastName)").tag(HouseholdChoreFilter.member(member.id))
                    }
                }
                .pickerStyle(.menu)
            }
        } label: {
            Label("Filter", systemImage: "line.3.horizontal.decrease")
        }
        .accessibilityIdentifier("householdChoresFilter")
    }

    private var groupingMenu: some View {
        Menu {
            Picker("Group by", selection: $grouping) {
                ForEach(HouseholdDoneGrouping.allCases) { option in
                    Label(LocalizedStringKey(option.rawValue), systemImage: option.symbol).tag(option)
                }
            }
        } label: {
            Label("Group by", systemImage: "rectangle.3.group")
        }
        .accessibilityIdentifier("householdChoresGrouping")
    }

    private func filterTitle(_ filter: HouseholdChoreFilter) -> LocalizedStringKey {
        switch filter {
        case .all: "All chores"
        case .assignedToMe: tab == .done ? "Done by me" : "Assigned to me"
        case .unassigned: "Unassigned"
        case .awaitingApproval: "Awaiting approval"
        case .member(let id):
            if let member = viewModel.household?.members.first(where: { $0.id == id }) {
                "\(member.nickname ?? member.firstName)"
            } else {
                "Member"
            }
        }
    }

    // MARK: Empty states

    @ViewBuilder private func emptyState(now: Date) -> some View {
        switch tab {
        case .active:
            if viewModel.activeSections(filter: filter, now: now).isEmpty {
                if viewModel.chores.isEmpty && (viewModel.isLoadingChores || viewModel.household == nil) {
                    ProgressView()
                } else if let error = viewModel.choresErrorMessage, viewModel.chores.isEmpty {
                    ContentUnavailableView("Unable to load chores", systemImage: "wifi.exclamationmark",
                                           description: Text(error))
                } else if filter != .all {
                    ContentUnavailableView("No matching chores", systemImage: "line.3.horizontal.decrease",
                                           description: Text("No chores to do match this filter."))
                } else if viewModel.chores.isEmpty {
                    ContentUnavailableView("No chores yet", systemImage: "checklist",
                                           description: Text("Chores created in this household will show up here."))
                } else {
                    ContentUnavailableView("All caught up", systemImage: "checkmark.seal",
                                           description: Text("Nothing is left to do. Finished chores are on the Done tab."))
                }
            }
        case .done:
            let entries = viewModel.completions.filter {
                HouseholdChoreGrouping.matches($0, filter: filter, me: viewModel.household?.me.id)
            }
            if entries.isEmpty {
                if viewModel.isLoadingCompletions {
                    ProgressView()
                } else if let error = viewModel.completionsErrorMessage {
                    ContentUnavailableView("Unable to load finished chores", systemImage: "wifi.exclamationmark",
                                           description: Text(error))
                } else if filter != .all && !viewModel.completions.isEmpty {
                    ContentUnavailableView("No matching chores", systemImage: "line.3.horizontal.decrease",
                                           description: Text("No finished chores match this filter."))
                } else {
                    ContentUnavailableView("Nothing finished yet", systemImage: "checkmark.circle",
                                           description: Text("Chores show up here once they're completed and approved."))
                }
            }
        }
    }
}

#Preview {
    NavigationStack {
        HouseholdChoreListView(viewModel: HouseholdDetailViewModel(
            householdId: PreviewHouseholdRepository.mockedData[0].id,
            store: DependencyContainer.mock().store,
            choreRepository: PreviewChoreRepository()
        ))
    }
    .environment(AppState())
    .environment(HouseholdRouter())
    .environment(\.container, DependencyContainer.mock())
}
