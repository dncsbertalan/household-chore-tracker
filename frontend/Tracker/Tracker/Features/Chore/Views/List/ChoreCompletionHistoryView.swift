import SwiftUI

/// Paged list of recent completions across all of the user's chores.
struct ChoreCompletionHistoryView: View {
    let fetch: (_ page: Int) async throws -> [ChoreHistoryEntryResponse]

    var body: some View {
        PagedList(emptyTitle: "No completions yet", emptySystemImage: "clock", fetch: fetch) { entry in
            NavigationLink(value: ChoreRoute.detail(entry.choreId)) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text(entry.title).font(.headline)
                    Text(entry.submittedAt.formatted()).font(.subheadline)
                    HStack(spacing: Theme.Spacing.xs) {
                        AvatarView(firstName: entry.memberName, lastName: "", size: Theme.AvatarSize.tiny)
                        Text(entry.memberName).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, Theme.Spacing.xs)
            }
        }
        .navigationTitle("Completion history")
        .navigationBarTitleDisplayMode(.inline)
        .smoothScrollEdges()
    }
}
