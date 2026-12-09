#if DEBUG
import SwiftUI

/// Debug builds only: the session state and the offline outbox, oldest change first, with each change's payload.
struct DeveloperView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.container) private var container
    @State private var isSyncing = false

    private var offlineSync: OfflineSync { container.offlineSync }

    var body: some View {
        List {
            Section("Session") {
                LabeledContent("Authenticated", value: appState.isAuthenticated ? "Yes" : "No")
                LabeledContent("Online", value: appState.isOnline ? "Yes" : "No")
                LabeledContent("User ID") { Text(appState.currentUserId?.uuidString ?? "–").textSelection(.enabled) }
                LabeledContent("Offline data for") { Text(offlineSync.userId?.uuidString ?? "–").textSelection(.enabled) }
                if let error = appState.currentUserError {
                    LabeledContent("Profile error", value: error)
                }
                if offlineSync.needsSignIn {
                    Label("Waiting for sign-in to send changes", systemImage: "person.badge.key")
                        .foregroundStyle(Theme.Colors.warning)
                }
            }

            Section {
                if offlineSync.pending.isEmpty {
                    Text("The outbox is empty.").foregroundStyle(.secondary)
                }
                ForEach(offlineSync.pending) { entry in
                    OutboxEntryRow(entry: entry, choreTitle: offlineSync.choreTitle(entry.mutation.choreId),
                                   householdName: container.store.households.value(for: entry.householdId)?.name)
                }
            } header: {
                Text("Outbox (\(offlineSync.pendingCount))")
            }

            if !offlineSync.notices.isEmpty {
                Section("Refused changes") {
                    ForEach(offlineSync.notices) { Text($0.message).font(.subheadline) }
                }
            }
        }
        .navigationTitle("Developer")
        .navigationBarTitleDisplayMode(.inline)
        .smoothScrollEdges()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if isSyncing { ProgressView() } else {
                    Button("Sync now", systemImage: "arrow.triangle.2.circlepath") {
                        Task {
                            isSyncing = true
                            await offlineSync.syncNow()
                            isSyncing = false
                        }
                    }
                    .disabled(offlineSync.pending.isEmpty || !appState.isOnline)
                }
            }
        }
    }
}

/// One waiting change; expands to its metadata and the JSON that will be sent.
private struct OutboxEntryRow: View {
    let entry: OutboxEntry
    let choreTitle: String?
    let householdName: String?

    var body: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                field("Entry", entry.id.uuidString)
                field("Chore", entry.mutation.choreId.uuidString)
                field("Household", householdName.map { "\($0) · \(entry.householdId)" } ?? entry.householdId.uuidString)
                field("Base version", String(entry.baseVersion))
                field("Idempotency key", entry.idempotencyKey.uuidString)
                field("Created", entry.createdAt.formatted(date: .abbreviated, time: .standard))
                field("Attempts", String(entry.attempts))
                if let error = entry.lastError { field("Last error", error) }
                Text(payload)
                    .font(.caption.monospaced())
                    .padding(Theme.Spacing.sm)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.Colors.fill, in: RoundedRectangle(cornerRadius: Theme.CornerRadius.sm))
            }
            .textSelection(.enabled)
        } label: {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                HStack {
                    StatusBadge(title: LocalizedStringKey(entry.mutation.kind.rawValue), tint: tint)
                    Text(choreTitle ?? entry.mutation.choreId.uuidString).font(.headline).lineLimit(1)
                }
                Text("\(entry.createdAt, style: .relative) ago · \(entry.attempts) attempts")
                    .font(.caption)
                    .foregroundStyle(entry.lastError == nil ? Color.secondary : Theme.Colors.danger)
            }
        }
    }

    private var tint: Color {
        switch entry.mutation.kind {
        case .complete: Theme.Colors.success
        case .start: Theme.Colors.info
        case .create: Theme.Colors.brand
        }
    }

    private func field(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.caption2).foregroundStyle(.secondary)
            Text(value).font(.caption.monospaced())
        }
    }

    private var payload: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(entry.mutation) else { return "Couldn't encode the change." }
        return String(decoding: data, as: UTF8.self)
    }
}

#Preview {
    NavigationStack { DeveloperView() }
        .environment(AppState())
        .environment(\.container, DependencyContainer.mock())
}
#endif
