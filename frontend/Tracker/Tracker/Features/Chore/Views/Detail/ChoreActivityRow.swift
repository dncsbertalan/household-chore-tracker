import SwiftUI

/// One completion in a chore's history: who did it, when, and whether it was on time.
struct ChoreActivityRow: View {
    let entry: ChoreHistoryEntryResponse
    let member: HouseholdMemberResponse?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            ChorePersonRow(member: member, fallback: entry.memberName, caption: entry.submittedAt.formatted())
            if let due = entry.dueAt {
                let isLate = entry.submittedAt > due
                Label(isLate ? LocalizedStringKey("Completed late") : "Completed on time",
                      systemImage: isLate ? "clock" : "checkmark.circle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    // Lines the label up with the name, past the avatar.
                    .padding(.leading, Theme.AvatarSize.medium + Theme.Spacing.md)
            }
        }
    }
}
