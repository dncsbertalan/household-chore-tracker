import SwiftUI

/// A chore in the main list: its summary, the household it belongs to when the user is in several,
/// and a quick Start / Complete button when that action is available.
struct ChoreListRow: View {
    let chore: ChoreResponse
    let section: ChoreSection
    /// Shown only when the user belongs to more than one household.
    let householdName: String?
    let isActing: Bool
    let isOnline: Bool
    let onQuickAction: () -> Void

    private var canStart: Bool { chore.actions?.canCreateOccurrence == true }
    private var canComplete: Bool { chore.actions?.canComplete == true }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            NavigationLink(value: ChoreRoute.detail(chore.id)) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    ChoreSummaryView(chore: chore, section: section)
                    if let householdName {
                        Label(householdName, systemImage: "house")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            if canStart || canComplete {
                Button(action: onQuickAction) {
                    if canStart { Label("Start", systemImage: "play.fill") }
                    else { Label("Complete chore", systemImage: "checkmark") }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(isActing || !isOnline)
            }
        }
        .padding(.vertical, Theme.Spacing.xs)
    }
}
