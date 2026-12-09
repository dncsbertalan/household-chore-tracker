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
    /// Deleting asks first; the question is anchored to the row, so on iPhone it points at the chore being deleted.
    func choreRowActions(_ permissions: ChoreRowPermissions, chore: ChoreResponse,
                         isEnabled: Bool = true, isOnline: Bool = true,
                         onQuickAction: @escaping () -> Void,
                         onEdit: @escaping () -> Void,
                         onDelete: @escaping () async -> Void) -> some View {
        modifier(ChoreRowActions(permissions: permissions, chore: chore, isEnabled: isEnabled, isOnline: isOnline,
                                 onQuickAction: onQuickAction, onEdit: onEdit, onDelete: onDelete))
    }

    /// Presents the edit form for chores chosen from a list.
    /// - Parameters:
    ///   - editing: Set it to a chore to open the edit form.
    ///   - household: Loads the full household (members and roles) the edit form needs.
    ///   - onChange: Called after a chore was edited.
    func choreMutations(editing: Binding<ChoreResponse?>,
                        household: @escaping (UUID) async throws -> HouseholdResponse,
                        onChange: @escaping () -> Void) -> some View {
        sheet(item: editing) { chore in
            ChoreEditSheet(chore: chore, household: household, onSaved: {
                editing.wrappedValue = nil
                onChange()
            })
        }
    }
}

private struct ChoreRowActions: ViewModifier {
    let permissions: ChoreRowPermissions
    let chore: ChoreResponse
    let isEnabled: Bool
    let isOnline: Bool
    let onQuickAction: () -> Void
    let onEdit: () -> Void
    let onDelete: () async -> Void

    @State private var isConfirmingDelete = false

    func body(content: Content) -> some View {
        let canChange = isEnabled && isOnline
        content
            .swipeActions(edge: .trailing, allowsFullSwipe: permissions.hasQuickAction) {
                if permissions.hasQuickAction {
                    Button(action: onQuickAction) { quickLabel }
                        .tint(Theme.Colors.success)
                        .disabled(!isEnabled)
                }
                if permissions.canDelete {
                    Button { isConfirmingDelete = true } label: { Label("Delete", systemImage: "trash") }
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
                    Button(action: onQuickAction) { quickLabel }.disabled(!isEnabled)
                }
                if permissions.canEdit {
                    Button("Edit chore", systemImage: "pencil", action: onEdit).disabled(!canChange)
                }
                if permissions.canDelete {
                    Divider()
                    Button("Delete chore", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
                        .disabled(!canChange)
                }
                if !isOnline && (permissions.canEdit || permissions.canDelete) {
                    Text("Available when you're back online")
                }
            }
            .confirmationDialog("Delete this chore?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                Button("Delete \"\(chore.title)\"", role: .destructive) { Task { await onDelete() } }
            } message: {
                Text("Its schedule and completion history are removed for everyone in the household.")
            }
    }

    @ViewBuilder private var quickLabel: some View {
        if permissions.canStart { Label("Start", systemImage: "play.fill") }
        else { Label("Complete", systemImage: "checkmark") }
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
