import SwiftUI

/// A list that loads its items page by page with a "Load more" button.
/// Keeps its paging state locally, so callers only provide how to fetch a page and how to draw a row.
struct PagedList<Item: Identifiable, Row: View>: View {
    let emptyTitle: LocalizedStringKey
    let emptySystemImage: String
    var pageSize = 50
    let fetch: (_ page: Int) async throws -> [Item]
    @ViewBuilder let row: (Item) -> Row

    @State private var items: [Item] = []
    @State private var page = 0
    @State private var hasMore = true
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        List {
            ForEach(items) { row($0) }
            if let errorMessage { Text(errorMessage).foregroundStyle(.secondary) }
            if isLoading {
                ProgressView()
            } else if hasMore {
                Button(items.isEmpty ? "Retry" : "Load more") { Task { await loadNextPage() } }
            }
        }
        .overlay {
            if items.isEmpty && !hasMore { ContentUnavailableView(emptyTitle, systemImage: emptySystemImage) }
        }
        .task { if items.isEmpty { await loadNextPage() } }
    }

    private func loadNextPage() async {
        guard hasMore, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let batch = try await fetch(page)
            try Task.checkCancellation()
            let seen = Set(items.map(\.id))
            items += batch.filter { !seen.contains($0.id) }
            page += 1
            hasMore = batch.count == pageSize
            errorMessage = nil
        } catch {
            if !Task.isCancelled { errorMessage = error.localizedDescription }
        }
    }
}
