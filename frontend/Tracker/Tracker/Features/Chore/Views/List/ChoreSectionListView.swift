import SwiftUI

/// Every chore in one section of the Chores tab, opened from the section's "Show all" link.
/// Uses the same filter as the Chores tab, so the counts match.
struct ChoreSectionListView: View {
    let viewModel: ChoreListViewModel
    let section: ChoreSection
    @Environment(AppState.self) private var appState
    @Environment(\.container) private var container
    @State private var editing: ChoreResponse?
    @State private var deleting: ChoreResponse?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { clock in
            let items = viewModel.sections(now: clock.date, userId: appState.currentUserId)
                .first { $0.section == section }?.items ?? []
            List {
                Section {
                    ForEach(items) { chore in
                        ChoreListRow(chore: chore, section: section, viewModel: viewModel,
                                     editing: $editing, deleting: $deleting)
                    }
                } header: {
                    if !items.isEmpty { ChoreSectionHeader(section: section, count: items.count) }
                } footer: {
                    if !items.isEmpty, let hint = section.hint { Text(hint) }
                }
            }
            .animation(.default, value: items.map(\.id))
            .overlay {
                if items.isEmpty {
                    ContentUnavailableView("All caught up", systemImage: "checkmark.circle",
                                           description: Text("Nothing is left in this section."))
                }
            }
        }
        .navigationTitle(LocalizedStringKey(section.rawValue))
        .smoothScrollEdges()
        .task(id: container.serverEvents.choreRevision) { await viewModel.load(revision: container.serverEvents.choreRevision) }
        .refreshable { await viewModel.load(refreshHouseholds: true) }
        .sensoryFeedback(.success, trigger: viewModel.successCount)
        .choreMutations(editing: $editing, deleting: $deleting, household: viewModel.household(_:),
                        onDelete: { chore in
                            if await viewModel.delete(chore) { container.serverEvents.choresChanged(chore.id) }
                        },
                        onChange: { Task { await viewModel.load() } })
    }
}
