import SwiftUI

/// Floating controls at the bottom of the chore detail screen: the success notice, review status and the primary actions.
/// It floats over the content instead of reserving a bar in the safe area, so it only takes the space its controls need.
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

    private var requiresApproval: Bool { actions.contains(where: \.isComplete) && detail.required > 0 }

    /// Whether there is any text to show above the buttons.
    private var hasInfo: Bool {
        notice != nil || !isOnline || requestedApproval != nil || pending != nil || isAssignedElsewhere || requiresApproval
    }

    var body: some View {
        if hasInfo || !actions.isEmpty {
            VStack(spacing: Theme.Spacing.sm) {
                if hasInfo { info }
                ForEach(actions, id: \.self) { action in
                    ChoreDetailActionButton(action: action, isRunning: isRunning(action)) { onAction(action) }
                        .disabled(isBusy || !isOnline)
                }
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.bottom, Theme.Spacing.sm)
        }
    }

    /// Notice and status lines, on glass so they stay readable over the content scrolling underneath.
    private var info: some View {
        VStack(spacing: Theme.Spacing.xs) {
            if let notice {
                ChoreCompletionNotice(notice: notice, chore: detail.chore, onDismiss: onDismissNotice)
            }
            if !isOnline { Label("Offline", systemImage: "wifi.slash") }
            status
            if requiresApproval {
                Text("Your completion will require approval.")
            }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
        .padding(.horizontal, Theme.Spacing.lg)
        .padding(.vertical, Theme.Spacing.sm)
        .frame(maxWidth: .infinity)
        .glassEffect(.regular, in: .rect(cornerRadius: Theme.CornerRadius.xl))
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
