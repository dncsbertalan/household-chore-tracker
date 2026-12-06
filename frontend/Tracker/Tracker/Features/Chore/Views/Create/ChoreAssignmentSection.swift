import SwiftUI

/// Form section for choosing which household members a new chore is assigned to.
struct ChoreAssignmentSection: View {
    let household: HouseholdResponse
    @Binding var selection: Set<UUID>
    let canAssign: Bool

    var body: some View {
        Section {
            ForEach(household.members) { member in
                SelectableMemberRow(member: member, isCurrentUser: member.userId == household.me.userId,
                                    isSelected: selection.contains(member.id)) { selection.toggle(member.id) }
                    .disabled(!canAssign)
            }
        } header: {
            Text("Assign members")
        } footer: {
            Text("Select members of your household to assign this task to.")
        }
    }
}
