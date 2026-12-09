import SwiftUI

/// One chore in the Chores tab or a full section list: links to the detail screen and offers the row actions.
struct ChoreListRow: View {
    let chore: ChoreResponse
    let section: ChoreSection
    let viewModel: ChoreListViewModel
    @Binding var editing: ChoreResponse?
    @Environment(AppState.self) private var appState
    @Environment(\.container) private var container

    var body: some View {
        let permissions = ChoreRowPermissions(chore: chore,
                                              permissions: viewModel.permissions(for: chore, userId: appState.currentUserId))
        NavigationLink(value: ChoreRoute.detail(chore.id)) {
            ChoreRow(chore: chore, section: section, householdName: householdName,
                     isActing: viewModel.acting.contains(chore.id))
        }
        .choreRowActions(permissions, chore: chore, isEnabled: !viewModel.acting.contains(chore.id), isOnline: appState.isOnline,
                         onQuickAction: { Task { await viewModel.act(on: chore) } },
                         onEdit: { editing = chore },
                         onDelete: {
                             if await viewModel.delete(chore) { container.serverEvents.choresChanged(chore.id) }
                         })
    }

    /// The household is only worth naming when the user belongs to more than one.
    private var householdName: String? {
        guard viewModel.households.count > 1 else { return nil }
        return viewModel.households.first { $0.id == chore.householdId }?.name
    }
}
