import SwiftUI

/// What the chore list shows when there is nothing to list: a spinner, a load error, or an empty message.
struct ChoreListEmptyState: View {
    let hasChores: Bool
    let isLoading: Bool
    let hasError: Bool

    var body: some View {
        if isLoading && !hasChores {
            ProgressView()
        } else if hasError && !hasChores {
            ContentUnavailableView("Unable to load chores", systemImage: "wifi.exclamationmark",
                                   description: Text("Pull down to try again."))
        } else if hasChores {
            ContentUnavailableView("All caught up", systemImage: "checkmark.circle",
                                   description: Text("Nothing needs doing right now. Upcoming chores appear when they're due."))
        } else {
            ContentUnavailableView("No assigned chores", systemImage: "checklist",
                                   description: Text("Chores assigned to you show up here."))
        }
    }
}
