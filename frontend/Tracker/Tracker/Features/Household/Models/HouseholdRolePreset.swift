import SwiftUI

/// Ready-made roles offered when creating a role. They only prefill the form: the role is saved like any other,
/// so the household can rename it or change its permissions afterwards.
nonisolated struct HouseholdRolePreset: Identifiable, Sendable {
    let id: String
    let name: LocalizedStringResource
    let summary: LocalizedStringResource
    let systemImage: String
    let permissions: Set<HouseholdPermission>

    static let all: [HouseholdRolePreset] = [
        HouseholdRolePreset(id: "administrator", name: "Administrator",
                            summary: "Everything, including roles and deleting the household.",
                            systemImage: "crown", permissions: Set(HouseholdPermission.allCases)),
        HouseholdRolePreset(id: "parent", name: "Parent",
                            summary: "Runs the chores and the members, approves completions.",
                            systemImage: "figure.and.child.holdinghands",
                            permissions: [.update, .memberView, .memberInvite, .memberAssignRole, .roleView,
                                          .choreCreate, .choreUpdate, .choreDelete, .choreAssignMember, .choreComplete,
                                          .choreReopen, .choreApproveCompletion, .choreSelfApproveCompletion]),
        HouseholdRolePreset(id: "roommate", name: "Roommate",
                            summary: "Shares the work as an equal: creates, assigns and approves chores.",
                            systemImage: "person.2",
                            permissions: [.memberView, .memberInvite, .choreCreate, .choreUpdate, .choreAssignMember,
                                          .choreComplete, .choreApproveCompletion]),
        HouseholdRolePreset(id: "child", name: "Child",
                            summary: "Sees the household and completes their own chores.",
                            systemImage: "figure.child", permissions: [.memberView, .choreComplete]),
        HouseholdRolePreset(id: "guest", name: "Guest",
                            summary: "Only completes the chores given to them.",
                            systemImage: "suitcase.rolling", permissions: [.choreComplete])
    ]
}
