import Foundation

extension ChoreResponse.Completion {
    /// Number of reviewers who approved this submission.
    var positiveVotes: Int { approvals?.filter { $0.decision == "APPROVED" }.count ?? 0 }
    /// Approvals still needed before the submission is finalized.
    var remaining: Int { max(0, (requiredApprovalCount ?? 0) - positiveVotes) }
}
