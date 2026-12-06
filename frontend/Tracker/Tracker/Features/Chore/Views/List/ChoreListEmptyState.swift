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
            ContentUnavailableView("Unable to load chores", systemImage: "wifi.exclamationmark",
                                   description: Text("Pull down to try again."))
        } else {
            ContentUnavailableView(title, systemImage: hasChores ? "checkmark.circle" : "checklist",
                                   description: Text(message))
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

    private var message: LocalizedStringKey {
        switch filter {
        case .mine: "Chores assigned to you show up here."
        case .approvals: "When someone finishes a chore that needs a review, it waits here."
        case .unassigned: "Chores that anyone can pick up show up here."
        case .all where hasChores: "Nothing needs doing right now. Upcoming chores appear when they're due."
        case .all: "Open a household and tap + to create your first chore, or describe it and let the assistant draft it."
        }
    }
}
