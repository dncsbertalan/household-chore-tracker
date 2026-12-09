import Foundation
import Observation

@Observable
@MainActor
final class HouseholdMemberDetailViewModel {
    private(set) var isSaving = false
    var errorMessage: String?

    @ObservationIgnored private let repository: any HouseholdRepositoryProtocol
    @ObservationIgnored private let store: DataStore
    /// The member as the screen was opened with, shown until the household is in the store.
    @ObservationIgnored private let initialMember: HouseholdMemberResponse
    @ObservationIgnored private var nicknameRequest: UpdateMemberNicknameRequest?
    @ObservationIgnored private var nicknameKey = UUID()
    @ObservationIgnored private var lastRequest: AssignHouseholdRoleRequest?
    @ObservationIgnored private var idempotencyKey = UUID()

    init(member: HouseholdMemberResponse, store: DataStore, repository: any HouseholdRepositoryProtocol) {
        self.initialMember = member
        self.store = store
        self.repository = repository
    }

    var household: HouseholdResponse? { store.households.value(for: initialMember.householdId) }
    var member: HouseholdMemberResponse { household?.members.first { $0.id == initialMember.id } ?? initialMember }
    var isLoading: Bool { store.households.isLoading(initialMember.householdId) }
    var householdToken: Int { store.households.token(for: initialMember.householdId) }

    /// Chores the member is responsible for: assigned to the chore or to its current occurrence.
    var chores: [ChoreResponse]? {
        guard let all = store.householdChores.value(for: initialMember.householdId) else { return choresFailed ? [] : nil }
        return all.filter {
            $0.assignedMemberIds.contains(member.id) || $0.occurrence?.assignedMemberIds?.contains(member.id) == true
        }
    }
    var choresToken: Int { store.householdChores.token(for: initialMember.householdId) }

    /// Set when the chores couldn't be loaded, so the section stops showing a spinner.
    private(set) var choresFailed = false

    func loadChores() async {
        do {
            try await store.householdChores.ensureFresh(initialMember.householdId)
            choresFailed = false
        } catch is CancellationError {
        } catch { choresFailed = true }
    }

    var canAssignRole: Bool {
        household?.me.householdRole.permissions.contains(HouseholdPermission.memberAssignRole) == true
    }

    var roles: [HouseholdRoleResponse] { household?.roles ?? [] }

    func load(force: Bool = false) async {
        guard !isSaving else { return }
        do {
            if force { try await store.households.refresh(initialMember.householdId) }
            else { try await store.households.ensureFresh(initialMember.householdId) }
        } catch is CancellationError {
        } catch {
            guard !Task.isCancelled else { return }
            errorMessage = error.localizedDescription
        }
    }

    func assign(_ role: HouseholdRoleResponse) async -> Bool {
        guard canAssignRole, !isSaving, !isLoading,
              roles.contains(where: { $0.id == role.id }), role.id != member.householdRole.id else { return false }
        
        isSaving = true
        errorMessage = nil
        
        defer { isSaving = false }
        
        let request = AssignHouseholdRoleRequest(roleId: role.id, memberVersion: member.version, roleVersion: role.version)
        if lastRequest != request {
            lastRequest = request
            idempotencyKey = UUID()
        }
        do {
            let response = try await repository.assignRole(householdId: member.householdId, memberId: member.id,
                                                           request: request, idempotencyKey: idempotencyKey)
            update(response)
            return true
        } catch is CancellationError {
            return false
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func canSaveNickname(_ value: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return !isLoading && !isSaving && trimmed.utf16.count <= 100 && trimmed != (member.nickname ?? "")
    }

    func saveNickname(_ value: String) async -> Bool {
        guard canSaveNickname(value) else { return false }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let request = UpdateMemberNicknameRequest(nickname: trimmed.isEmpty ? nil : trimmed, version: member.version)
        if nicknameRequest != request { nicknameRequest = request; nicknameKey = UUID() }
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }
        do {
            let updated = try await repository.updateNickname(householdId: member.householdId, memberId: member.id,
                                                               request: request, idempotencyKey: nicknameKey)
            store.households.update(updated.householdId) { household in
                household.members = household.members.map { $0.id == updated.id ? updated : $0 }
                if household.me.id == updated.id { household.me = updated }
            }
            store.householdSummaries.invalidateAll()
            return true
        } catch is CancellationError { return false }
        catch { errorMessage = error.localizedDescription; return false }
    }

    private func update(_ response: HouseholdResponse) {
        store.households.put(response, for: response.id)
        store.choresChanged()
    }
}
