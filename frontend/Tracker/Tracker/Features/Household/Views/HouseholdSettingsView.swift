import SwiftUI

/// Household settings: edit details, remove members, manage sent invitations, leave or delete the household.
/// Each action only shows when the user's role allows it.
struct HouseholdSettingsView: View {
    @State var viewModel: HouseholdSettingsViewModel
    @Environment(HouseholdRouter.self) private var router
    @Environment(AppState.self) private var appState
    @Environment(\.container) private var container
    @State private var name = ""
    @State private var description = ""
    @State private var confirming: Confirmation?
    @State private var isEditingPicture = false

    fileprivate enum Confirmation: Identifiable {
        case remove(HouseholdMemberResponse), revoke(HouseholdInvitationResponse), leave, delete
        var id: String {
            switch self {
            case .remove(let member): "remove-\(member.id)"
            case .revoke(let invitation): "revoke-\(invitation.id)"
            case .leave: "leave"
            case .delete: "delete"
            }
        }
    }

    var body: some View {
        List {
            if let household = viewModel.household {
                detailsSection
                membersSection(household)
                if viewModel.canSeeRoles {
                    Section {
                        NavigationLink(value: HouseholdRoute.householdRoles(household.id)) {
                            Label("Household roles", systemImage: "person.2.badge.key")
                        }
                    }
                }
                if viewModel.canManageInvitations { invitationsSection(household) }
                dangerSection
            }
        }
        .listSectionSpacing(Theme.Spacing.xl)
        .navigationTitle("Household settings")
        .navigationBarTitleDisplayMode(.inline)
        .smoothScrollEdges(includingBottom: true)
        .overlay {
            if viewModel.household == nil && viewModel.isLoading { ProgressView() }
        }
        .toolbar {
            if viewModel.canEdit {
                ToolbarItem(placement: .confirmationAction) {
                    if viewModel.isSaving { ProgressView() } else {
                        Button("Save", systemImage: "checkmark") {
                            Task {
                                if await viewModel.save(name: name, description: description) {
                                    container.serverEvents.householdsChanged()
                                }
                            }
                        }
                        .disabled(!viewModel.canSave(name: name, description: description) || !appState.isOnline)
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if !appState.isOnline {
                Label("Settings need an internet connection.", systemImage: "wifi.slash")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(Theme.Spacing.sm)
                    .background(.regularMaterial, in: Capsule())
            }
        }
        .task(id: viewModel.householdToken) { await viewModel.load() }
        .task(id: viewModel.invitationsToken) { await viewModel.load() }
        .onChange(of: viewModel.household?.version, initial: true) {
            name = viewModel.household?.name ?? ""
            description = viewModel.household?.description ?? ""
        }
        .onChange(of: router.sheet) { old, new in
            if case .createHouseholdInvitation = old, new == nil { Task { await viewModel.load(force: true) } }
        }
        .refreshable { await viewModel.load(force: true) }
        .alert("Unable to update the household", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("common.ok", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    // MARK: Sections

    private var detailsSection: some View {
        Section {
            HStack(spacing: Theme.Spacing.md) {
                HouseholdPicture(imageURL: viewModel.household?.imageUrl, size: Theme.Size.rowTile + Theme.Spacing.lg)
                if viewModel.canEdit {
                    Button(viewModel.household?.imageUrl == nil ? "Add picture" : "Change picture") {
                        isEditingPicture = true
                    }
                    .pictureEditing(isPresented: $isEditingPicture, title: "Household picture", shape: .roundedSquare,
                                    hasPicture: viewModel.household?.imageUrl != nil,
                                    save: { jpeg in
                                        try await viewModel.changeImage(jpeg)
                                        container.serverEvents.householdsChanged()
                                    },
                                    remove: {
                                        try await viewModel.removeImage()
                                        container.serverEvents.householdsChanged()
                                    })
                }
            }
            TextField("Name", text: $name)
                .textInputAutocapitalization(.words)
            TextField("Description", text: $description, axis: .vertical)
                .lineLimit(2...5)
        } header: {
            Text("Details")
        } footer: {
            if !viewModel.canEdit { Text("Your role can't edit the household's details.") }
        }
        .disabled(!viewModel.canEdit || !appState.isOnline)
    }

    private func membersSection(_ household: HouseholdResponse) -> some View {
        Section {
            ForEach(household.members) { member in
                // The same member screen as on the household screen; chore counts are left to that screen.
                NavigationLink(value: HouseholdRoute.householdMemberDetails(member, isCurrentUser: viewModel.isMe(member))) {
                    HouseholdMemberRow(member: member, isCurrentUser: viewModel.isMe(member)) {
                        if viewModel.busy.contains(member.id) { ProgressView() }
                    }
                }
                .swipeActions(edge: .trailing) {
                    if viewModel.canRemoveMembers && !viewModel.isMe(member) && appState.isOnline {
                        Button("Remove", systemImage: "person.badge.minus", role: .destructive) { confirming = .remove(member) }
                    }
                }
                .confirming(.remove(member), in: self)
            }
        } header: {
            Text("household.members")
        } footer: {
            if viewModel.canRemoveMembers { Text("Swipe left on a member to remove them from the household.") }
        }
    }

    private func invitationsSection(_ household: HouseholdResponse) -> some View {
        Section {
            ForEach(viewModel.pendingInvitations) { invitation in
                HStack(spacing: Theme.Spacing.md) {
                    Image(systemName: "envelope")
                        .foregroundStyle(.secondary)
                        .frame(width: Theme.AvatarSize.medium)
                    VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                        Text(invitation.email ?? String(localized: "Invited person")).font(.headline)
                        Group {
                            if let role = invitation.householdRoleName {
                                Text("\(role) · Expires \(invitation.expiresAt.formatted(date: .abbreviated, time: .omitted))")
                            } else {
                                Text("Expires \(invitation.expiresAt.formatted(date: .abbreviated, time: .shortened))")
                            }
                        }
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    if viewModel.busy.contains(invitation.id) { ProgressView() }
                }
                .swipeActions(edge: .trailing) {
                    if appState.isOnline {
                        Button("Revoke", systemImage: "xmark", role: .destructive) { confirming = .revoke(invitation) }
                    }
                }
                .confirming(.revoke(invitation), in: self)
            }
            Button("household.invitation.inviteMember", systemImage: "person.badge.plus") {
                router.present(.createHouseholdInvitation(household: household))
            }
            .disabled(!appState.isOnline)
        } header: {
            Text("Pending invitations")
        } footer: {
            if !viewModel.pendingInvitations.isEmpty { Text("Swipe left on an invitation to revoke it.") }
        }
    }

    private var dangerSection: some View {
        Section {
            dangerButton("Leave household", systemImage: "rectangle.portrait.and.arrow.right") { confirming = .leave }
                .confirming(.leave, in: self)
            if viewModel.canDelete {
                dangerButton("Delete household", systemImage: "trash") { confirming = .delete }
                    .confirming(.delete, in: self)
            }
        }
        .disabled(viewModel.isSaving || !appState.isOnline)
    }

    /// A destructive list button with a red icon; a list draws button icons in the accent colour otherwise.
    private func dangerButton(_ title: LocalizedStringKey, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(role: .destructive, action: action) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: systemImage)
                    .foregroundStyle(viewModel.isSaving || !appState.isOnline ? Theme.Colors.muted : Theme.Colors.danger)
            }
        }
    }

    // MARK: Confirmation

    /// Whether `action` is the one being confirmed.
    fileprivate func isConfirming(_ action: Confirmation) -> Binding<Bool> {
        Binding(get: { confirming?.id == action.id }, set: { if !$0 { confirming = nil } })
    }

    fileprivate func confirmationTitle(for action: Confirmation) -> LocalizedStringKey {
        switch action {
        case .remove: "Remove this member?"
        case .revoke: "Revoke this invitation?"
        case .leave: "Leave this household?"
        case .delete: "Delete this household?"
        }
    }

    fileprivate func confirmationMessage(for action: Confirmation) -> LocalizedStringKey {
        switch action {
        case .remove: "They lose access right away and are unassigned from its chores. Their past completions are kept."
        case .revoke: "The invitation can no longer be accepted."
        case .leave: "You lose access to its chores. You can only come back with a new invitation."
        case .delete: "This permanently deletes the household, its chores and their history for everyone. It can't be undone."
        }
    }

    @ViewBuilder fileprivate func confirmationButton(for action: Confirmation) -> some View {
        switch action {
        case .remove(let member):
            Button("Remove", role: .destructive) {
                Task { if await viewModel.remove(member) { container.serverEvents.householdsChanged() } }
            }
        case .revoke(let invitation):
            Button("Revoke", role: .destructive) { Task { await viewModel.revoke(invitation) } }
        case .leave:
            Button("Leave", role: .destructive) { Task { if await viewModel.leave() { finish() } } }
        case .delete:
            Button("Delete", role: .destructive) { Task { if await viewModel.delete() { finish() } } }
        }
    }

    /// After leaving or deleting, the household's screens no longer apply.
    private func finish() {
        appState.selectedHouseholdId = appState.selectedHouseholdId == viewModel.householdId ? nil : appState.selectedHouseholdId
        router.popToRoot()
        container.store.removeHousehold(viewModel.householdId)
        container.serverEvents.householdsChanged()
        container.serverEvents.choresChanged()
    }
}

private extension View {
    /// Asks before `action`, anchored to this row or button: on iPhone the question appears as a popover
    /// pointing at the view it is attached to, so it must sit on the thing that triggered it.
    func confirming(_ action: HouseholdSettingsView.Confirmation, in screen: HouseholdSettingsView) -> some View {
        confirmationDialog(screen.confirmationTitle(for: action), isPresented: screen.isConfirming(action),
                           titleVisibility: .visible) {
            screen.confirmationButton(for: action)
        } message: {
            Text(screen.confirmationMessage(for: action))
        }
    }
}

#Preview {
    NavigationStack {
        HouseholdSettingsView(viewModel: HouseholdSettingsViewModel(
            householdId: PreviewHouseholdRepository.mockedData[0].id,
            store: DependencyContainer.mock().store,
            repository: PreviewHouseholdRepository(),
            invitationRepository: PreviewHouseholdInvitationRepository()))
    }
    .environment(HouseholdRouter())
    .environment(AppState())
    .environment(\.container, DependencyContainer.mock())
}
