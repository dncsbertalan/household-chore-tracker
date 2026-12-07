import SwiftUI

/// The latest few completions, with a link to the full history.
struct ChoreRecentCompletionsSection: View {
    let entries: [ChoreHistoryEntryResponse]
    let member: (UUID) -> HouseholdMemberResponse?
    let onShowAll: () -> Void

    var body: some View {
        TitledSection("Recent completions") {
            Button("See all", action: onShowAll)
        } content: {
            ForEach(entries) { entry in
                ChoreActivityRow(entry: entry, member: member(entry.memberId))
            }
        }
    }
}
