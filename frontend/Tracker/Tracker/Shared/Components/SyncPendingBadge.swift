import SwiftUI

/// Marks a chore with a change made offline that hasn't reached the server yet.
struct SyncPendingBadge: View {
    var body: some View {
        StatusBadge(title: "Waiting to sync", systemImage: "arrow.triangle.2.circlepath", tint: Theme.Colors.warning)
            .accessibilityIdentifier("syncPending")
    }
}

#Preview {
    SyncPendingBadge()
}
