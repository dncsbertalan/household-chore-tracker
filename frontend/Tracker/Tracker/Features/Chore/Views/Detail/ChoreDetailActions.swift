import SwiftUI

/// The last part of the chore detail screen: the success notice, review status and the actions the user can take.
/// It scrolls with the rest of the content, after the recent completions.
struct ChoreDetailActions: View {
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

    /// The "Request changes" action waiting for the user to confirm it.
    @State private var confirmingReject: ChoreDetailAction?

    private var actions: [ChoreDetailAction] { detail.actions(requestedApproval: requestedApproval) }
    /// Starting and completing work offline; reviews wait for the connection.
    private func isAvailable(_ action: ChoreDetailAction) -> Bool { isOnline || action.worksOffline }
    private var hasBlockedAction: Bool { actions.contains { !isAvailable($0) } }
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
        notice != nil || hasBlockedAction || requestedApproval != nil || pending != nil || isAssignedElsewhere || requiresApproval
    }

    var body: some View {
        if hasInfo || !actions.isEmpty {
            VStack(spacing: Theme.Spacing.md) {
                if hasInfo { info }
                ForEach(actions, id: \.self) { action in
                    ChoreDetailActionButton(action: action, isRunning: isRunning(action)) {
                        if action.isReject { confirmingReject = action } else { onAction(action) }
                    }
                    .disabled(isBusy || !isAvailable(action))
                    // On the button itself, so the question points at "Request changes" rather than the screen.
                    .confirmationDialog("Request changes?", isPresented: Binding(
                        get: { confirmingReject == action }, set: { if !$0 { confirmingReject = nil } }
                    ), titleVisibility: .visible) {
                        Button("Request changes", role: .destructive) { onAction(action) }
                    } message: {
                        Text("This reopens the chore for another completion attempt.")
                    }
                }
            }
        }
    }

    /// Notice and status lines on a card above the buttons.
    private var info: some View {
        VStack(spacing: Theme.Spacing.xs) {
            if let notice {
                ChoreCompletionNotice(notice: notice, chore: detail.chore, onDismiss: onDismissNotice)
            }
            if hasBlockedAction { OfflineFootnote() }
            status
            if requiresApproval {
                Text("Your completion will require approval.")
            }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .cardStyle()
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
