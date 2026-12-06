import SwiftUI

/// What the chore list shows when there is nothing to list: a spinner, a load error, or an empty message for the filter.
struct ChoreListEmptyState: View {
    let filter: ChoreListViewModel.Filter
    let hasChores: Bool
    let isLoading: Bool
    let hasError: Bool

    var body: some View {
        if isLoading && !hasChores {
            ProgressView()
        } else if hasError && !hasChores {
            ContentUnavailableView("Unable to load chores", systemImage: "wifi.exclamationmark")
        } else {
            ContentUnavailableView(title, systemImage: "checkmark.circle")
        }
    }

    private var title: LocalizedStringKey {
        switch filter {
        case .mine: "No assigned chores"
        case .approvals: "No chores awaiting approval"
        case .unassigned: "No unassigned chores"
        case .all: hasChores ? "All caught up" : "No chores yet"
        }
    }
}
