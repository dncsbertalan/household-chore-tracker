//
//  HouseholdDetailView.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 18..
//

import SwiftUI

struct HouseholdDetailView: View {
    @Environment(HouseholdRouter.self) private var router
    @Environment(AppState.self) private var appState
    @Environment(\.container) private var container

    @State private var viewModel: HouseholdDetailViewModel
    @State private var editing: ChoreResponse?
    @State private var deleting: ChoreResponse?

    init(viewModel: HouseholdDetailViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        List {
            if let household = viewModel.household {
                Section {
                    HouseholdOverview(household: household, chores: viewModel.chores)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                Section {
                    ForEach(household.members) { member in
                        NavigationLink(value: HouseholdRoute.householdMemberDetails(member, isCurrentUser: member.userId == household.me.userId)) {
                            HouseholdMemberRow(member: member, isCurrentUser: member.userId == household.me.userId,
                                               choreCount: viewModel.choreCounts[member.id] ?? 0)
                        }
                    }
                } header: {
                    Text("household.members")
                } footer: {
                    Text("Tap a member to see their role and the chores they're responsible for.")
                }

                choresSection(household)
            }
        }
        .listSectionSpacing(Theme.Spacing.xl)
        .animation(.default, value: viewModel.chores.map(\.id))
        .navigationTitle(viewModel.title)
        .navigationBarTitleDisplayMode(.inline)
        .smoothScrollEdges()
        .overlay {
            if viewModel.isLoading && viewModel.household == nil { ProgressView() }
        }
        .toolbar {
            // Built from what is already known, so the buttons are there on the first frame and don't pop in.
            if viewModel.permissions(userId: appState.currentUserId).contains(.choreCreate) {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        if let household = viewModel.household {
                            Button("Create manually", systemImage: "square.and.pencil") { router.present(.createChore(household: household)) }
                            // Inside a list row the icon takes the tint, the same blue as the button, so it is set explicitly.
                Button { router.present(.assistedChore(household: household)) } label: {
                    Label {
                        Text("Create with help")
                    } icon: {
                        Image(systemName: "sparkles").foregroundStyle(.white)
                    }
                }
                        }
                    } label: {
                        Label("Create chore", systemImage: "plus")
                    }
                    .disabled(viewModel.household == nil)
                    .accessibilityIdentifier("createChore")
                }
            }
            // Roles, members and invitations live in the household settings.
            ToolbarItem(placement: .topBarTrailing) {
                Button { router.navigate(to: .householdSettings(viewModel.householdId)) } label: {
                    Label("Household settings", systemImage: "ellipsis")
                }
                .accessibilityIdentifier("householdSettings")
            }
        }
        .onChange(of: router.sheet) { old, new in
            if new == nil {
                switch old {
                case .createChore, .assistedChore: Task { await viewModel.load() }
                default: break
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
        .task(id: viewModel.choresToken) { await viewModel.loadChores() }
        .task(id: viewModel.householdToken) { await viewModel.loadHousehold() }
        .onChange(of: viewModel.isGone) { _, gone in
            // Deleted, or the user was removed: this screen no longer applies.
            if gone { router.popToRoot() }
        }
        .refreshable { await viewModel.load(force: true) }
        .alert("Unable to load household", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("Retry") { Task { await viewModel.load() } }
            Button("common.ok", role: .cancel) { viewModel.errorMessage = nil }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    /// The household's chores still to do, grouped like the Chores tab. Only the most urgent few fit here;
    /// "See all" opens every chore, including finished ones.
    @ViewBuilder private func choresSection(_ household: HouseholdResponse) -> some View {
        let permissions = household.me.householdRole.permissions
        let sections = viewModel.activeSections()
        let shown = HouseholdChoreGrouping.prefix(sections, limit: ChoreListView.maxChoresPerSection)
        if shown.isEmpty {
            Section {
                if viewModel.isLoadingChores && viewModel.chores.isEmpty {
                    ProgressView().frame(maxWidth: .infinity)
                } else if let error = viewModel.choresErrorMessage, viewModel.chores.isEmpty {
                    VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                        Text(error).foregroundStyle(.secondary)
                        Button("Retry") { Task { await viewModel.loadChores() } }
                    }
                } else if viewModel.chores.isEmpty {
                    emptyChores(household, canCreate: permissions.contains(.choreCreate))
                } else if sections.isEmpty {
                    Label("All caught up. Finished chores are under See all.", systemImage: "checkmark.seal")
                        .foregroundStyle(.secondary)
                }
            } header: {
                choresHeader(household)
            }
        }
        ForEach(shown, id: \.section) { group in
            Section {
                ForEach(group.items) { chore in
                    NavigationLink(value: HouseholdRoute.choreDetail(chore.id)) {
                        ChoreRow(chore: chore, isActing: viewModel.acting.contains(chore.id))
                    }
                    .choreRowActions(ChoreRowPermissions(chore: chore, permissions: permissions),
                                     isEnabled: appState.isOnline && !viewModel.acting.contains(chore.id),
                                     onQuickAction: { Task { await viewModel.act(on: chore) } },
                                     onEdit: { editing = chore },
                                     onDelete: { deleting = chore })
                }
            } header: {
                VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                    // The first group carries the list's title, so the chores read as one block.
                    if group.section == shown.first?.section { choresHeader(household) }
                    ChoreSectionHeader(section: group.section,
                                       count: sections.first { $0.section == group.section }?.items.count ?? group.items.count)
                }
            } footer: {
                if group.section == shown.last?.section {
                    let total = sections.reduce(0) { $0 + $1.items.count }
                    Text(total > ChoreListView.maxChoresPerSection
                         ? "Only the most urgent chores are shown here. Swipe left on a chore, or touch and hold it, to complete, edit or delete it."
                         : "Swipe left on a chore, or touch and hold it, to complete, edit or delete it.")
                }
            }
        }
    }

    private func choresHeader(_ household: HouseholdResponse) -> some View {
        HStack {
            Text("Chores")
            Spacer()
            if !viewModel.chores.isEmpty {
                NavigationLink(value: HouseholdRoute.householdChores(household.id)) {
                    Text("See all")
                }
                .font(.subheadline)
                .textCase(nil)
                .accessibilityIdentifier("seeAllChores")
            }
        }
    }

    /// Built by hand: ContentUnavailableView's action button collapses into a tall, empty capsule inside a list row.
    private func emptyChores(_ household: HouseholdResponse, canCreate: Bool) -> some View {
        VStack(spacing: Theme.Spacing.md) {
            Image(systemName: "checklist")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            VStack(spacing: Theme.Spacing.xs) {
                Text("No chores yet").font(.headline)
                Text(canCreate
                     ? "Create one yourself, or describe it and let the assistant fill in the details."
                     : "Chores created in this household will show up here.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            if canCreate {
                // Inside a list row the icon takes the tint, the same blue as the button, so it is set explicitly.
                Button { router.present(.assistedChore(household: household)) } label: {
                    Label {
                        Text("Create with help")
                    } icon: {
                        Image(systemName: "sparkles").foregroundStyle(.white)
                    }
                }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    .padding(.top, Theme.Spacing.xs)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.Spacing.xl)
    }
}

#Preview {
    NavigationStack {
        HouseholdDetailView(viewModel: HouseholdDetailViewModel(
            householdId: PreviewHouseholdRepository.mockedData[0].id,
            store: DependencyContainer.mock().store,
            choreRepository: PreviewChoreRepository()
        ))
    }
    .environment(HouseholdRouter())
    .environment(AppState())
    .environment(\.container, DependencyContainer.mock())
}
