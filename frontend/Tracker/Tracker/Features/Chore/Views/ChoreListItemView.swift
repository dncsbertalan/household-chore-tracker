import SwiftUI

struct ChoreListItemView: View {
    let chore: ChoreResponse
    var section: ChoreSection? = nil

    var body: some View {
        let state = section ?? chore.section(at: .now)
        HStack(alignment: .top, spacing: Theme.Spacing.md) {
            Image(systemName: state?.symbol ?? "checkmark.circle")
                .font(.title3).foregroundStyle(color(state)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(state == .idle ? chore.title : chore.occurrence?.title ?? chore.title).font(.headline).foregroundStyle(.primary)
                if state == .approval, let submission = chore.pendingCompletion {
                    Text("\(submission.approvals?.count ?? 0) of \(submission.requiredApprovalCount ?? chore.requiredApprovalCount) approvals")
                        .foregroundStyle(.orange)
                } else if state == .idle, let date = chore.completions?.first(where: { $0.status == "APPROVED" })?.submittedAt {
                    Text("Last completed \(date.formatted(date: .abbreviated, time: .omitted))")
                } else if let due = chore.occurrence?.dueAt, state != .idle {
                    Text("Due \(due.formatted(date: .abbreviated, time: .shortened))")
                } else if state == .upcoming, let date = chore.occurrence?.scheduledAt {
                    Text(date.formatted())
                }
                if let schedule = chore.schedule, !chore.isOnDemand { Text(schedule.summary) }
                if chore.assignedMemberIds.isEmpty { Label("Unassigned", systemImage: "person.crop.circle.dashed") }
            }
            .font(.subheadline).foregroundStyle(.secondary)
            Spacer(minLength: 0)
            if let member = chore.assignedMembers.first {
                AvatarView(firstName: member.firstName, lastName: member.lastName, imageURL: member.profileImageUrl,
                           userID: member.userId, size: 30)
                    .accessibilityLabel(member.nickname ?? member.firstName)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func color(_ section: ChoreSection?) -> Color {
        switch section {
        case .overdue: .red
        case .approval: .orange
        case .today, .inProgress: .accentColor
        case nil: .green
        default: .secondary
        }
    }
}
