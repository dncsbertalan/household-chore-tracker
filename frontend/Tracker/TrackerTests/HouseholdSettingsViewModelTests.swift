import XCTest
@testable import Tracker

@MainActor
final class HouseholdSettingsViewModelTests: XCTestCase {
    func testActionsFollowTheRoleAndOnlyPendingInvitationsAreListed() async {
        let households = SettingsHouseholdRepository(permissions: [.memberInvite])
        let viewModel = HouseholdSettingsViewModel(householdId: households.household.id,
                                                   store: .preview(households: households, invitations: SettingsInvitationRepository()),
                                                   repository: households,
                                                   invitationRepository: SettingsInvitationRepository())
        await viewModel.load()
        XCTAssertFalse(viewModel.canEdit)
        XCTAssertFalse(viewModel.canDelete)
        XCTAssertFalse(viewModel.canRemoveMembers)
        XCTAssertTrue(viewModel.canManageInvitations)
        XCTAssertEqual(viewModel.pendingInvitations.map(\.status), [.pending])
        let deleted = await viewModel.delete()
        XCTAssertFalse(deleted)
        let calls = await households.calls
        XCTAssertFalse(calls.contains { $0.hasPrefix("delete") })
    }

    func testDeleteSendsTheConfirmedVersionAndLeaveExplainsAConflict() async {
        let households = SettingsHouseholdRepository(permissions: HouseholdPermission.allCases, failsLeave: true)
        let viewModel = HouseholdSettingsViewModel(householdId: households.household.id,
                                                   store: .preview(households: households, invitations: SettingsInvitationRepository()),
                                                   repository: households,
                                                   invitationRepository: SettingsInvitationRepository())
        await viewModel.load()
        XCTAssertTrue(viewModel.canSave(name: "Renamed", description: ""))
        XCTAssertFalse(viewModel.canSave(name: "  ", description: ""))
        let left = await viewModel.leave()
        XCTAssertFalse(left)
        XCTAssertEqual(viewModel.errorMessage, String(localized: "You can't leave while you're the only member or the only one who can manage roles. Give someone else that role first, or delete the household."))
        let deleted = await viewModel.delete()
        XCTAssertTrue(deleted)
        let calls = await households.calls
        XCTAssertEqual(calls.last, "delete-7")
    }

    func testRolesStillHeldByMembersCannotBeDeleted() async {
        let viewModel = HouseholdRolesViewModel(householdId: PreviewHouseholdRepository.mockedData[0].id, store: .preview(),
                                                repository: PreviewHouseholdRoleRepository())
        await viewModel.load()
        let held = viewModel.roles[0]
        XCTAssertFalse(viewModel.holders(of: held).isEmpty)
        let deleted = await viewModel.delete(held)
        XCTAssertFalse(deleted)
        XCTAssertEqual(viewModel.roles.count, 1)
    }

    func testPresetsOnlyUseKnownPermissionsAndAdministratorHasAll() {
        XCTAssertEqual(Set(HouseholdRolePreset.all.map(\.id)).count, HouseholdRolePreset.all.count)
        XCTAssertEqual(HouseholdRolePreset.all.first?.permissions, Set(HouseholdPermission.allCases))
        XCTAssertTrue(HouseholdRolePreset.all.allSatisfy { $0.permissions.contains(.choreComplete) })
    }
}

private actor SettingsHouseholdRepository: HouseholdRepositoryProtocol {
    nonisolated let household: HouseholdResponse
    private let failsLeave: Bool
    var calls: [String] = []

    init(permissions: [HouseholdPermission], failsLeave: Bool = false) {
        let base = HouseholdResponse.mockData
        let me = base.me
        let role = HouseholdRoleResponse(householdRoleId: me.householdRole.id, householdId: base.id, name: "Role",
                                         isSystemRole: false, permissions: permissions, createdAt: .now, updatedAt: .now, version: 1)
        let member = HouseholdMemberResponse(householdMemberId: me.id, householdId: base.id, userId: me.userId, email: me.email,
                                             firstName: me.firstName, lastName: me.lastName, nickname: nil, householdRole: role,
                                             joinedAt: .now, createdAt: .now, updatedAt: .now, version: 1)
        household = HouseholdResponse(householdId: base.id, name: base.name, description: nil, members: [member],
                                      roles: [role], owner: member, me: member, createdAt: .now, version: 7)
        self.failsLeave = failsLeave
    }

    func get(householdId: UUID) async throws -> HouseholdResponse { household }
    func getSummaries() async throws -> [HouseholdSummaryResponse] { [] }
    func create(_ request: CreateHouseholdRequest, idempotencyKey: UUID) async throws {}
    func assignRole(householdId: UUID, memberId: UUID, request: AssignHouseholdRoleRequest, idempotencyKey: UUID) async throws -> HouseholdResponse { household }
    func updateNickname(householdId: UUID, memberId: UUID, request: UpdateMemberNicknameRequest, idempotencyKey: UUID) async throws -> HouseholdMemberResponse { household.me }
    func update(householdId: UUID, request: UpdateHouseholdRequest, idempotencyKey: UUID) async throws -> HouseholdResponse {
        calls.append("update"); return household
    }
    func delete(householdId: UUID, version: Int64, idempotencyKey: UUID) async throws { calls.append("delete-\(version)") }
    func removeMember(householdId: UUID, memberId: UUID, version: Int64, idempotencyKey: UUID) async throws { calls.append("remove") }
    func updateImage(householdId: UUID, jpeg: Data) async throws -> HouseholdResponse {
        calls.append("image"); return household
    }
    func removeImage(householdId: UUID) async throws -> HouseholdResponse {
        calls.append("remove-image"); return household
    }
    func leave(householdId: UUID, idempotencyKey: UUID) async throws {
        calls.append("leave")
        if failsLeave { throw APIError.conflict("At least one member must retain permission to update household roles.") }
    }
}

private struct SettingsInvitationRepository: HouseholdInvitationRepositoryProtocol {
    func invite(householdId: UUID, request: InviteHouseholdMemberRequest, idempotencyKey: UUID) async throws {}
    func accept(invitationId: UUID, idempotencyKey: UUID) async throws {}
    func decline(invitationId: UUID, idempotencyKey: UUID) async throws {}
    func getAllCurrentlyActive() async throws -> [HouseholdInvitationResponse] { [] }
    func getAll(householdId: UUID) async throws -> [HouseholdInvitationResponse] { HouseholdInvitationResponse.mockData2 }
    func revoke(householdId: UUID, invitationId: UUID, idempotencyKey: UUID) async throws {}
}
