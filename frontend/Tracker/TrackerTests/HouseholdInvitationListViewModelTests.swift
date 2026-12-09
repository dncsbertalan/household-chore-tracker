import XCTest
@testable import Tracker

@MainActor
final class HouseholdInvitationListViewModelTests: XCTestCase {
    func testHouseholdListReflectsResponsesAfterReload() async {
        let invitations = ControlledInvitationRepository(forgetsResponded: true)
        let households = CountingHouseholdRepository()
        let store = DataStore.preview(households: households, invitations: invitations)
        let list = HouseholdsViewModel(store: store)
        await list.load()
        XCTAssertEqual(list.householdInvitations.count, 2)
        XCTAssertTrue(list.householdSummaries.isEmpty)
        // The inbox is its own screen; the household list reloads when the server reports a change.
        let inbox = HouseholdInvitationListViewModel(store: store, householdInvitationRepository: invitations)
        await inbox.load()
        let first = inbox.householdInvitations[0]
        let second = inbox.householdInvitations[1]

        let accept = Task { await inbox.accept(first) }
        await invitations.waitForRequests(1)
        await households.addHousehold()
        await invitations.complete(first.id)
        await accept.value
        // Answering an invitation updates the shared inbox at once; the new household arrives with the server's event.
        XCTAssertEqual(list.householdInvitations.map(\.id), [second.id])
        store.householdsChanged()
        await list.load()
        XCTAssertEqual(list.householdInvitations.map(\.id), [second.id])
        XCTAssertEqual(list.householdSummaries.count, 1)

        let decline = Task { await inbox.decline(second) }
        await invitations.waitForRequests(2)
        await invitations.complete(second.id)
        await decline.value
        store.invitationsChanged()
        await list.loadInvitations()
        XCTAssertTrue(list.householdInvitations.isEmpty)
        XCTAssertTrue(inbox.householdInvitations.isEmpty)
        XCTAssertEqual(list.householdSummaries.count, 1)
        let calls = await households.calls
        XCTAssertEqual(calls, 2)
    }

    func testRequestsAreIndependentAndDuplicateActionsAreIgnored() async {
        let repository = ControlledInvitationRepository()
        let viewModel = HouseholdInvitationListViewModel(store: .preview(invitations: repository),
                                                         householdInvitationRepository: repository)
        await viewModel.load()
        let first = viewModel.householdInvitations[0]
        let second = viewModel.householdInvitations[1]

        let accept = Task { await viewModel.accept(first) }
        await repository.waitForRequests(1)
        XCTAssertEqual(viewModel.processingInvitationIDs, [first.id])
        await viewModel.decline(first)

        let decline = Task { await viewModel.decline(second) }
        await repository.waitForRequests(2)
        XCTAssertEqual(viewModel.processingInvitationIDs, [first.id, second.id])
        let count = await repository.requestCount
        XCTAssertEqual(count, 2)

        await repository.complete(first.id)
        await accept.value
        XCTAssertEqual(viewModel.processingInvitationIDs, [second.id])
        XCTAssertEqual(viewModel.householdInvitations.map(\.id), [second.id])

        await repository.complete(second.id, failing: true)
        await decline.value
        XCTAssertTrue(viewModel.processingInvitationIDs.isEmpty)
        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertEqual(viewModel.householdInvitations.map(\.id), [second.id])

        let retry = Task { await viewModel.decline(second) }
        await repository.waitForRequests(3)
        let keys = await repository.keys
        XCTAssertEqual(keys[1], keys[2])
        await repository.complete(second.id)
        await retry.value
        XCTAssertTrue(viewModel.householdInvitations.isEmpty)
        // A stale inbox response must not reintroduce completed invitations.
        await viewModel.load(force: true)
        XCTAssertTrue(viewModel.householdInvitations.isEmpty)
    }
}

private actor ControlledInvitationRepository: HouseholdInvitationRepositoryProtocol {
    func getAll(householdId: UUID) async throws -> [HouseholdInvitationResponse] { invitations }
    func revoke(householdId: UUID, invitationId: UUID, idempotencyKey: UUID) async throws {}
    /// When true, answered invitations drop out of later loads, like on the server.
    let forgetsResponded: Bool
    private var responded: Set<UUID> = []
    init(forgetsResponded: Bool = false) { self.forgetsResponded = forgetsResponded }
    func invite(householdId: UUID, request: InviteHouseholdMemberRequest, idempotencyKey: UUID) async throws {}
    let invitations = (0..<2).map { _ in
        HouseholdInvitationResponse(
            householdInvitationId: UUID(), householdId: UUID(), householdName: "Home",
            invitedByLastName: "Test", invitedByFirstName: "User", status: .pending,
            expiresAt: .distantFuture, createdAt: .now
        )
    }
    var keys: [UUID] = []
    var requestCount: Int { keys.count }
    private var pending: [UUID: CheckedContinuation<Void, any Error>] = [:]

    func getAllCurrentlyActive() async throws -> [HouseholdInvitationResponse] {
        forgetsResponded ? invitations.filter { !responded.contains($0.id) } : invitations
    }
    func accept(invitationId: UUID, idempotencyKey: UUID) async throws {
        try await suspend(invitationId, key: idempotencyKey)
    }
    func decline(invitationId: UUID, idempotencyKey: UUID) async throws {
        try await suspend(invitationId, key: idempotencyKey)
    }
    private func suspend(_ id: UUID, key: UUID) async throws {
        keys.append(key)
        try await withCheckedThrowingContinuation { pending[id] = $0 }
    }
    func waitForRequests(_ count: Int) async {
        while requestCount < count { await Task.yield() }
    }
    func complete(_ id: UUID, failing: Bool = false) {
        let continuation = pending.removeValue(forKey: id)
        if failing {
            continuation?.resume(throwing: URLError(.notConnectedToInternet))
        } else {
            responded.insert(id)
            continuation?.resume()
        }
    }
}

private actor CountingHouseholdRepository: HouseholdRepositoryProtocol {
    func update(householdId: UUID, request: UpdateHouseholdRequest, idempotencyKey: UUID) async throws -> HouseholdResponse {
        try await get(householdId: householdId)
    }
    func delete(householdId: UUID, version: Int64, idempotencyKey: UUID) async throws {}
    func removeMember(householdId: UUID, memberId: UUID, version: Int64, idempotencyKey: UUID) async throws {}
    func leave(householdId: UUID, idempotencyKey: UUID) async throws {}
    func updateImage(householdId: UUID, jpeg: Data) async throws -> HouseholdResponse { try await get(householdId: householdId) }
    func removeImage(householdId: UUID) async throws -> HouseholdResponse { try await get(householdId: householdId) }
    func assignRole(householdId: UUID, memberId: UUID, request: AssignHouseholdRoleRequest, idempotencyKey: UUID) async throws -> HouseholdResponse {
        try await get(householdId: householdId)
    }
    func get(householdId: UUID) async throws -> HouseholdResponse {
        try await PreviewHouseholdRepository().get(householdId: householdId)
    }
    func updateNickname(householdId: UUID, memberId: UUID, request: UpdateMemberNicknameRequest, idempotencyKey: UUID) async throws -> HouseholdMemberResponse {
        try await PreviewHouseholdRepository().updateNickname(householdId: householdId, memberId: memberId, request: request, idempotencyKey: idempotencyKey)
    }

    func create(_ request: CreateHouseholdRequest, idempotencyKey: UUID) async throws {}
    var calls = 0
    private var summaries: [HouseholdSummaryResponse] = []
    func getSummaries() async throws -> [HouseholdSummaryResponse] {
        calls += 1
        return summaries
    }
    func addHousehold() {
        summaries = [HouseholdSummaryResponse(householdId: UUID(), name: "Joined home", description: nil, members: [])]
    }
}
