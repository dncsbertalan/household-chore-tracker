import SwiftUI

/// What the user may do with a chore straight from a list, based on the server's grants and the user's role.
struct ChoreRowPermissions {
    var canStart = false
    var canComplete = false
    var canEdit = false
    var canDelete = false

    init(chore: ChoreResponse, permissions: [HouseholdPermission]) {
        let status = chore.occurrence?.occurrenceStatus
        let isOpen = status == nil || status == .pending || status == .inProgress
        canStart = chore.actions?.canCreateOccurrence == true
        canComplete = !canStart && chore.actions?.canComplete == true && chore.occurrence != nil && isOpen
        canEdit = permissions.contains(.choreUpdate) && isOpen
        canDelete = permissions.contains(.choreDelete)
    }

    var hasQuickAction: Bool { canStart || canComplete }
}

extension View {
    /// Adds swipe-left and touch-and-hold actions to a chore row: start or complete, edit and delete.
    /// Only the actions the user may take are shown. A full swipe runs the start or complete action.
    /// Starting and completing also work offline; editing and deleting wait until `isOnline`.
    func choreRowActions(_ permissions: ChoreRowPermissions, isEnabled: Bool = true, isOnline: Bool = true,
                         onQuickAction: @escaping () -> Void,
                         onEdit: @escaping () -> Void,
                         onDelete: @escaping () -> Void) -> some View {
        let canChange = isEnabled && isOnline
        return swipeActions(edge: .trailing, allowsFullSwipe: permissions.hasQuickAction) {
            if permissions.hasQuickAction {
                Button(action: onQuickAction) { quickLabel(permissions) }
                    .tint(Theme.Colors.success)
                    .disabled(!isEnabled)
            }
            if permissions.canDelete {
                Button(action: onDelete) { Label("Delete", systemImage: "trash") }
                    .tint(Theme.Colors.danger)
                    .disabled(!canChange)
            }
            if permissions.canEdit {
                Button(action: onEdit) { Label("Edit", systemImage: "pencil") }
                    .tint(Theme.Colors.info)
                    .disabled(!canChange)
            }
        }
        .contextMenu {
            if permissions.hasQuickAction {
                Button(action: onQuickAction) { quickLabel(permissions) }.disabled(!isEnabled)
            }
            if permissions.canEdit {
                Button("Edit chore", systemImage: "pencil", action: onEdit).disabled(!canChange)
            }
            if permissions.canDelete {
                Divider()
                Button("Delete chore", systemImage: "trash", role: .destructive, action: onDelete).disabled(!canChange)
            }
            if !isOnline && (permissions.canEdit || permissions.canDelete) {
                Text("Available when you're back online")
            }
        }
    }

    @ViewBuilder private func quickLabel(_ permissions: ChoreRowPermissions) -> some View {
        if permissions.canStart { Label("Start", systemImage: "play.fill") }
        else { Label("Complete", systemImage: "checkmark") }
    }

    /// Presents the edit form and the delete confirmation for chores chosen from a list.
    /// - Parameters:
    ///   - editing: Set it to a chore to open the edit form.
    ///   - deleting: Set it to a chore to ask before deleting it.
    ///   - household: Loads the full household (members and roles) the edit form needs.
    ///   - onDelete: Deletes the confirmed chore.
    ///   - onChange: Called after a chore was edited.
    func choreMutations(editing: Binding<ChoreResponse?>, deleting: Binding<ChoreResponse?>,
                        household: @escaping (UUID) async throws -> HouseholdResponse,
                        onDelete: @escaping (ChoreResponse) async -> Void,
                        onChange: @escaping () -> Void) -> some View {
        sheet(item: editing) { chore in
            ChoreEditSheet(chore: chore, household: household, onSaved: {
                editing.wrappedValue = nil
                onChange()
            })
        }
        .confirmationDialog("Delete this chore?", isPresented: Binding(
            get: { deleting.wrappedValue != nil }, set: { if !$0 { deleting.wrappedValue = nil } }
        ), titleVisibility: .visible, presenting: deleting.wrappedValue) { chore in
            Button("Delete \"\(chore.title)\"", role: .destructive) { Task { await onDelete(chore) } }
        } message: { _ in
            Text("Its schedule and completion history are removed for everyone in the household.")
        }
    }
}

/// Loads the household a chore belongs to, then shows the edit form for it.
private struct ChoreEditSheet: View {
    let chore: ChoreResponse
    let household: (UUID) async throws -> HouseholdResponse
    let onSaved: () -> Void
    @Environment(\.container) private var container
    @Environment(\.dismiss) private var dismiss
    @State private var loaded: HouseholdResponse?
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            if let loaded {
                CreateChoreView(viewModel: CreateChoreViewModel(household: loaded, repository: container.choreRepository,
                                                                editing: chore),
                                showsCancel: true, onCreated: onSaved)
            } else {
                Group {
                    if let errorMessage {
                        ContentUnavailableView {
                            Label("Unable to open chore", systemImage: "exclamationmark.triangle")
                        } description: { Text(errorMessage) } actions: {
                            Button("Retry") { Task { await load() } }
                        }
                    } else {
                        ProgressView()
                    }
                }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button { dismiss() } label: { Label("Cancel", systemImage: "xmark") }
                    }
                }
            }
        }
        .task { await load() }
    }

    private func load() async {
        errorMessage = nil
        do { loaded = try await household(chore.householdId) }
        catch { errorMessage = error.localizedDescription }
    }
}
