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
                            memberRow(member, household: household)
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
        .navigationTitle(viewModel.household?.name ?? "household.household")
        .smoothScrollEdges()
        .overlay {
            if viewModel.isLoading && viewModel.household == nil { ProgressView() }
        }
        .toolbar {
            if let household = viewModel.household,
               household.me.householdRole.permissions.contains(where: {
                   [.roleView, .roleCreate, .roleUpdate, .roleDelete, .memberAssignRole, .memberRemove, .memberView, .memberInvite].contains($0)
               }) {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { router.navigate(to: .householdRoles(household.id)) } label: {
                        Label("Household roles", systemImage: "person.2")
                    }
                }
            }
            if let household = viewModel.household,
               household.me.householdRole.permissions.contains(.memberInvite) == true {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { router.present(.createHouseholdInvitation(household: household)) } label: {
                        Label("household.invitation.inviteMember", systemImage: "person.badge.plus")
                    }
                    .accessibilityIdentifier("inviteHouseholdMember")
                }
            }
            if let household = viewModel.household,
               household.me.householdRole.permissions.contains(.choreCreate) {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Create manually", systemImage: "square.and.pencil") { router.present(.createChore(household: household)) }
                        Button("Create with help", systemImage: "sparkles") { router.present(.assistedChore(household: household)) }
                    } label: {
                        Label("Create chore", systemImage: "plus")
                    }
                    .accessibilityIdentifier("createChore")
                }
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
        .task(id: container.serverEvents.choreRevision) { await viewModel.loadChores() }
        .task(id: container.serverEvents.householdRevision) { await viewModel.load() }
        .refreshable { await viewModel.load() }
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

    private func memberRow(_ member: HouseholdMemberResponse, household: HouseholdResponse) -> some View {
        HStack(spacing: Theme.Spacing.md) {
            AvatarView(firstName: member.firstName, lastName: member.lastName, imageURL: member.profileImageUrl,
                       userID: member.userId, size: Theme.AvatarSize.medium)
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                HouseholdMemberNameView(member: member, isCurrentUser: member.userId == household.me.userId)
                Text(member.householdRole.name)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: Theme.Spacing.sm)
            let count = viewModel.choreCounts[member.id] ?? 0
            if count > 0 {
                StatusBadge(title: "\(count) chores", systemImage: "checklist", tint: Theme.Colors.brand)
            }
        }
        .padding(.vertical, Theme.Spacing.xxs)
    }

    @ViewBuilder private func choresSection(_ household: HouseholdResponse) -> some View {
        let permissions = household.me.householdRole.permissions
        Section {
            if viewModel.isLoadingChores && viewModel.chores.isEmpty {
                ProgressView().frame(maxWidth: .infinity)
            } else if let error = viewModel.choresErrorMessage, viewModel.chores.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                    Text(error).foregroundStyle(.secondary)
                    Button("Retry") { Task { await viewModel.loadChores() } }
                }
            } else if viewModel.chores.isEmpty {
                // Built by hand: ContentUnavailableView's action button collapses into a tall, empty capsule inside a list row.
                VStack(spacing: Theme.Spacing.md) {
                    Image(systemName: "checklist")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                    VStack(spacing: Theme.Spacing.xs) {
                        Text("No chores yet").font(.headline)
                        Text(permissions.contains(.choreCreate)
                             ? "Create one yourself, or describe it and let the assistant fill in the details."
                             : "Chores created in this household will show up here.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .multilineTextAlignment(.center)
                    if permissions.contains(.choreCreate) {
                        Button("Create with help", systemImage: "sparkles") { router.present(.assistedChore(household: household)) }
                            .buttonStyle(.glassProminent)
                            .buttonBorderShape(.capsule)
                            .fixedSize()
                            .padding(.top, Theme.Spacing.xs)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, Theme.Spacing.xl)
            }
            ForEach(sortedChores) { chore in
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
            HStack {
                Text("Chores")
                Spacer()
                if !viewModel.chores.isEmpty {
                    Button("See all") { appState.selectedTab = .chores }
                        .font(.subheadline)
                        .textCase(nil)
                }
            }
        } footer: {
            if !viewModel.chores.isEmpty {
                Text("Most urgent first. Swipe left on a chore, or touch and hold it, to complete, edit or delete it.")
            }
        }
    }

    /// Chores ordered like the Chores tab: overdue first, finished ones last.
    private var sortedChores: [ChoreResponse] {
        let order = Dictionary(uniqueKeysWithValues: ChoreSection.allCases.enumerated().map { ($1, $0) })
        let now = Date.now
        return viewModel.chores.sorted { lhs, rhs in
            let left = lhs.section(at: now).flatMap { order[$0] } ?? .max
            let right = rhs.section(at: now).flatMap { order[$0] } ?? .max
            if left != right { return left < right }
            return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
        }
    }
}

#Preview {
    NavigationStack {
        HouseholdDetailView(viewModel: HouseholdDetailViewModel(
            householdId: PreviewHouseholdRepository.mockedData[0].id,
            householdRepository: PreviewHouseholdRepository(),
            choreRepository: PreviewChoreRepository()
        ))
    }
    .environment(HouseholdRouter())
    .environment(AppState())
    .environment(\.container, DependencyContainer.mock())
}
