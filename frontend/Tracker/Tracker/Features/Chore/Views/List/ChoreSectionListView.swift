import SwiftUI

/// Every chore in one section of the Chores tab, opened from the section's "Show all" link.
/// Uses the same filter as the Chores tab, so the counts match.
struct ChoreSectionListView: View {
    let viewModel: ChoreListViewModel
    let section: ChoreSection
    @Environment(AppState.self) private var appState
    @State private var editing: ChoreResponse?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { clock in
            let items = viewModel.sections(now: clock.date, userId: appState.currentUserId)
                .first { $0.section == section }?.items ?? []
            List {
                Section {
                    ForEach(items) { chore in
                        ChoreListRow(chore: chore, section: section, viewModel: viewModel,
                                     editing: $editing)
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
        .navigationBarTitleDisplayMode(.inline)
        .smoothScrollEdges()
        .task(id: viewModel.token) { await viewModel.load() }
        .refreshable { await viewModel.load(force: true) }
        .sensoryFeedback(.success, trigger: viewModel.successCount)
        .choreMutations(editing: $editing, household: viewModel.household(_:),
                        onChange: { Task { await viewModel.load() } })
    }
}
