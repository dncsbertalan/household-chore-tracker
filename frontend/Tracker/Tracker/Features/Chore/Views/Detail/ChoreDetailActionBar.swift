import SwiftUI

/// Bottom bar of the chore detail screen: the success notice, review status and the primary actions.
struct ChoreDetailActionBar: View {
    let detail: ChoreDetailPresentation
    /// The completion a notification asked the user to review, if the screen was opened from one.
    let requestedApproval: UUID?
    let myMemberId: UUID?
    let isOnline: Bool
    let isBusy: Bool
    let notice: String?
    let onDismissNotice: () -> Void
    let isRunning: (ChoreDetailAction) -> Bool
    let onAction: (ChoreDetailAction) -> Void

    private var actions: [ChoreDetailAction] { detail.actions(requestedApproval: requestedApproval) }
    private var pending: ChoreResponse.Completion? { detail.chore.pendingCompletion }

    /// The user could act, but the current occurrence belongs to someone else.
    private var isAssignedElsewhere: Bool {
        guard actions.isEmpty, detail.canEditOccurrence, let myMemberId else { return false }
        let ids = detail.chore.occurrence?.assignedMemberIds ?? []
        return !ids.isEmpty && !ids.contains(myMemberId)
    }

    private var isVisible: Bool {
        !actions.isEmpty || notice != nil || !isOnline || requestedApproval != nil || pending != nil || isAssignedElsewhere
    }

    var body: some View {
        if isVisible {
            VStack(spacing: Theme.Spacing.sm) {
                if let notice {
                    ChoreCompletionNotice(notice: notice, chore: detail.chore, onDismiss: onDismissNotice)
                }
                if !isOnline { Label("Offline", systemImage: "wifi.slash") }
                status
                ForEach(actions, id: \.self) { action in
                    ChoreDetailActionButton(action: action, isRunning: isRunning(action)) { onAction(action) }
                        .disabled(isBusy || !isOnline)
                }
                if actions.contains(where: \.isComplete), detail.required > 0 {
                    Text("Your completion will require approval.")
                }
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            .padding(.horizontal, Theme.Spacing.lg)
            .padding(.vertical, actions.isEmpty ? Theme.Spacing.xs : Theme.Spacing.md)
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder private var status: some View {
        if let requestedApproval, pending?.id != requestedApproval {
            Text("chore.approval.unavailable")
        } else if let pending {
            if pending.approvals?.contains(where: { $0.reviewedByHouseholdMemberId == myMemberId }) == true {
                Label("Approval recorded", systemImage: "checkmark.circle")
            } else if pending.completedByHouseholdMemberId == myMemberId {
                Label("Completion submitted", systemImage: "paperplane")
            }
            Text("Approvals remaining: \(pending.remaining)")
        } else if isAssignedElsewhere {
            Text("This chore is assigned to another member.")
        }
    }
}
