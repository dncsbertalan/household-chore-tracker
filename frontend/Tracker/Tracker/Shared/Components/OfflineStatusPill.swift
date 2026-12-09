import SwiftUI

/// A small capsule saying the app is offline or still sending offline changes, with how many are waiting.
/// Hidden when online with nothing to send.
struct OfflineStatusPill: View {
    let isOnline: Bool
    let pendingCount: Int

    var body: some View {
        if let title {
            Label(title, systemImage: isOnline ? "arrow.triangle.2.circlepath" : "wifi.slash")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.horizontal, Theme.Spacing.md)
                .padding(.vertical, Theme.Spacing.sm)
                .background(.regularMaterial, in: Capsule())
                .accessibilityIdentifier("offlineStatus")
        }
    }

    private var title: LocalizedStringKey? {
        switch (isOnline, pendingCount) {
        case (true, 0): nil
        case (true, let count): "Syncing \(count) changes"
        case (false, 0): "Offline · Showing saved chores"
        case (false, let count): "Offline · \(count) changes waiting"
        }
    }
}

/// Offline changes the server refused, each with a button to dismiss it.
struct SyncNoticeSection: View {
    let notices: [SyncNotice]
    let onDismiss: (SyncNotice) -> Void

    var body: some View {
        if !notices.isEmpty {
            Section {
                ForEach(notices) { notice in
                    HStack(alignment: .top, spacing: Theme.Spacing.md) {
                        Image(systemName: "exclamationmark.arrow.triangle.2.circlepath")
                            .foregroundStyle(Theme.Colors.warning)
                        Text(notice.message)
                            .font(.subheadline)
                        Spacer(minLength: 0)
                        Button("Dismiss", systemImage: "xmark") { onDismiss(notice) }
                            .labelStyle(.iconOnly)
                            .buttonStyle(.borderless)
                            .foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("Couldn't sync")
            }
        }
    }
}

#Preview {
    VStack {
        OfflineStatusPill(isOnline: false, pendingCount: 2)
        OfflineStatusPill(isOnline: false, pendingCount: 0)
        OfflineStatusPill(isOnline: true, pendingCount: 1)
    }
}
