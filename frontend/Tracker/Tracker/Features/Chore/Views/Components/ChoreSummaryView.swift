import SwiftUI

/// Compact summary of a chore for list rows: status symbol, title, timing and the first assignee.
struct ChoreSummaryView: View {
    let chore: ChoreResponse
    /// Pass the section the chore is listed under; otherwise it is computed for the current time.
    var section: ChoreSection? = nil

    var body: some View {
        let state = section ?? chore.section(at: .now)
        HStack(alignment: .top, spacing: Theme.Spacing.md) {
            Image(systemName: state.symbol)
                .font(.title3)
                .foregroundStyle(state.tint)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(state == .idle ? chore.title : chore.occurrence?.title ?? chore.title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                timing(state)
                if let schedule = chore.schedule, !chore.isOnDemand { Text(schedule.summary) }
                if chore.assignedMemberIds.isEmpty { Label("Unassigned", systemImage: "person.crop.circle.dashed") }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

            Spacer(minLength: 0)

            if let member = chore.assignedMembers.first {
                AvatarView(firstName: member.firstName, lastName: member.lastName, imageURL: member.profileImageUrl,
                           userID: member.userId, size: Theme.AvatarSize.small)
                    .accessibilityLabel(member.nickname ?? member.firstName)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func timing(_ state: ChoreSection?) -> some View {
        if state == .approval, let submission = chore.pendingCompletion {
            Text("\(submission.approvals?.count ?? 0) of \(submission.requiredApprovalCount ?? chore.requiredApprovalCount) approvals")
                .foregroundStyle(Theme.Colors.warning)
        } else if state == .idle, let date = chore.completions?.first(where: { $0.status == "APPROVED" })?.submittedAt {
            Text("Last completed \(date.formatted(date: .abbreviated, time: .omitted))")
        } else if let due = chore.occurrence?.dueAt, state != .idle {
            Text("Due \(due.formatted(date: .abbreviated, time: .shortened))")
        } else if state == .upcoming, let date = chore.occurrence?.scheduledAt {
            Text(date.formatted())
        }
    }
}
