import SwiftUI

/// Full, paged completion history of a single chore.
struct ChoreDetailHistoryView: View {
    let household: HouseholdResponse?
    let fetch: (_ page: Int) async throws -> [ChoreHistoryEntryResponse]

    var body: some View {
        PagedList(emptyTitle: "No completions yet", emptySystemImage: "clock", fetch: fetch) { entry in
            ChoreActivityRow(entry: entry, member: household?.members.first { $0.id == entry.memberId })
        }
        .navigationTitle("Completion history")
        .navigationBarTitleDisplayMode(.inline)
        .smoothScrollEdges()
    }
}
