import SwiftUI

/// Shows who submitted the current completion and how far its review has progressed,
/// or who requested changes when the last attempt was rejected.
struct ChoreReviewPanel: View {
    let submission: ChoreResponse.Completion
    let household: HouseholdResponse?
    let chore: ChoreResponse

    private var isRejected: Bool { submission.status == "REJECTED" }
    private var tint: Color { isRejected ? Theme.Colors.danger : Theme.Colors.warning }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
            Label(isRejected ? LocalizedStringKey("Changes requested") : "Awaiting approval",
                  systemImage: isRejected ? "arrow.uturn.backward.circle" : "person.badge.clock")
                .font(.headline)
                .foregroundStyle(tint)
            if isRejected { rejectionDetails } else { approvalProgress }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle(tint: tint)
    }

    @ViewBuilder private var rejectionDetails: some View {
        if let review = submission.approvals?.last(where: { $0.decision == "REJECTED" }) {
            ChorePersonRow(member: member(review.reviewedByHouseholdMemberId), caption: review.reviewedAt?.formatted())
        }
        Text("The chore is open again and can be submitted after the changes are made.")
            .font(.subheadline)
    }

    @ViewBuilder private var approvalProgress: some View {
        let required = submission.requiredApprovalCount ?? chore.requiredApprovalCount
        ChorePersonRow(member: member(submission.completedByHouseholdMemberId),
                       isMe: household?.me.id == submission.completedByHouseholdMemberId,
                       caption: submission.submittedAt.map { String(localized: "Submitted \($0.formatted())") })
        ProgressView(value: Double(min(submission.positiveVotes, required)), total: Double(max(1, required))) {
            Text("\(submission.positiveVotes) of \(required) approvals").font(.subheadline.bold())
        }
        .tint(tint)
        ForEach((submission.approvals ?? []).filter { $0.decision == "APPROVED" }, id: \.reviewedByHouseholdMemberId) { review in
            ChorePersonRow(member: member(review.reviewedByHouseholdMemberId),
                           isMe: review.reviewedByHouseholdMemberId == household?.me.id,
                           caption: review.reviewedAt.map { String(localized: "Approved \($0.formatted())") })
        }
    }

    private func member(_ id: UUID?) -> HouseholdMemberResponse? {
        household?.members.first { $0.id == id } ?? chore.assignedMembers.first { $0.id == id }
    }
}
