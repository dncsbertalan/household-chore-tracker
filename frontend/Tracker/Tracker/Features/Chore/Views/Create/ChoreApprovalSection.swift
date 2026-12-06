import SwiftUI

/// Form section for how many approvals a completion needs.
struct ChoreApprovalSection: View {
    @Binding var requiredApprovals: Int
    /// How many eligible reviewers the current assignment allows.
    let maxApprovals: Int

    var body: some View {
        Section {
            Stepper("Required approvals: \(requiredApprovals)", value: $requiredApprovals,
                    in: 0...max(requiredApprovals, maxApprovals))
        } header: {
            Text("Approvals")
        } footer: {
            if requiredApprovals > maxApprovals {
                Text("Too few eligible reviewers for this assignment.").foregroundStyle(Theme.Colors.danger)
            } else {
                Text("The amount of approvals needed for this task to be completed.")
            }
        }
    }
}
