import Foundation
import Observation

/// Household settings: details, members, sent invitations, leaving and deleting.
@Observable
@MainActor
final class HouseholdSettingsViewModel {
    private(set) var isSaving = false
    /// Members and invitations with a request in flight.
    private(set) var busy: Set<UUID> = []
    var errorMessage: String?

    @ObservationIgnored let householdId: UUID
    @ObservationIgnored private let store: DataStore
    @ObservationIgnored private let repository: any HouseholdRepositoryProtocol
    @ObservationIgnored private let invitationRepository: any HouseholdInvitationRepositoryProtocol
    /// One idempotency key per action, reused while the same request is retried.
    @ObservationIgnored private var keys: [String: UUID] = [:]

    init(householdId: UUID, store: DataStore, repository: any HouseholdRepositoryProtocol,
         invitationRepository: any HouseholdInvitationRepositoryProtocol) {
        self.householdId = householdId
        self.store = store
        self.repository = repository
        self.invitationRepository = invitationRepository
    }

    var household: HouseholdResponse? { store.households.value(for: householdId) }
    private var invitations: [HouseholdInvitationResponse] {
        canManageInvitations ? store.sentInvitations.value(for: householdId) ?? [] : []
    }
    var isLoading: Bool { store.households.isLoading(householdId) }
    /// Change when the household or its invitations go stale; the screen keys its refresh on them.
    var householdToken: Int { store.households.token(for: householdId) }
    var invitationsToken: Int { store.sentInvitations.token(for: householdId) }

    private var permissions: [HouseholdPermission] { household?.me.householdRole.permissions ?? [] }
    var canEdit: Bool { permissions.contains(.update) }
    var canDelete: Bool { permissions.contains(.delete) }
    var canRemoveMembers: Bool { permissions.contains(.memberRemove) }
    var canManageInvitations: Bool { permissions.contains(.memberInvite) }
    var canSeeRoles: Bool { permissions.contains { [.roleView, .roleCreate, .roleUpdate, .roleDelete, .memberAssignRole].contains($0) } }

    var pendingInvitations: [HouseholdInvitationResponse] {
        invitations.filter { $0.status == .pending }.sorted { $0.createdAt > $1.createdAt }
    }

    func isMe(_ member: HouseholdMemberResponse) -> Bool { member.userId == household?.me.userId }

    /// Brings the household and, when the user may manage them, its invitations up to date.
    func load(force: Bool = false) async {
        do {
            if force { try await store.households.refresh(householdId) } else { try await store.households.ensureFresh(householdId) }
            if canManageInvitations {
                if force { try await store.sentInvitations.refresh(householdId) } else { try await store.sentInvitations.ensureFresh(householdId) }
            }
        } catch is CancellationError {
        } catch {
            guard !Task.isCancelled else { return }
            errorMessage = error.localizedDescription
        }
    }

    func canSave(name: String, description: String) -> Bool {
        guard let household, canEdit, !isSaving else { return false }
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let description = description.trimmingCharacters(in: .whitespacesAndNewlines)
        return !name.isEmpty && name.count <= 100 && description.count <= 500
            && (name != household.name || description != (household.description ?? ""))
    }

    func save(name: String, description: String) async -> Bool {
        guard let household, canSave(name: name, description: description) else { return false }
        let trimmed = description.trimmingCharacters(in: .whitespacesAndNewlines)
        let request = UpdateHouseholdRequest(name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                                             description: trimmed.isEmpty ? nil : trimmed, version: household.version)
        let action = "update-\(request.name)-\(request.description ?? "")-\(request.version)"
        return await run(key: action) {
            let updated = try await self.repository.update(householdId: self.householdId, request: request,
                                                           idempotencyKey: self.key(for: action))
            self.store.households.put(updated, for: self.householdId)
        }
    }

    /// Saves a new picture, already prepared by `PictureJPEG`. Throws so the picture sheet can show the error.
    func changeImage(_ jpeg: Data) async throws {
        guard canEdit else { return }
        store.households.put(try await repository.updateImage(householdId: householdId, jpeg: jpeg), for: householdId)
    }

    func removeImage() async throws {
        guard canEdit else { return }
        store.households.put(try await repository.removeImage(householdId: householdId), for: householdId)
    }

    func remove(_ member: HouseholdMemberResponse) async -> Bool {
        guard canRemoveMembers, !isMe(member), busy.insert(member.id).inserted else { return false }
        defer { busy.remove(member.id) }
        let action = "remove-\(member.id)-\(member.version)"
        let removed = await run(key: action, marksSaving: false) {
            try await self.repository.removeMember(householdId: self.householdId, memberId: member.id,
                                                   version: member.version, idempotencyKey: self.key(for: action))
        }
        if removed { await load(force: true) }
        return removed
    }

    func revoke(_ invitation: HouseholdInvitationResponse) async -> Bool {
        guard canManageInvitations, busy.insert(invitation.id).inserted else { return false }
        defer { busy.remove(invitation.id) }
        let action = "revoke-\(invitation.id)"
        let revoked = await run(key: action, marksSaving: false) {
            try await self.invitationRepository.revoke(householdId: self.householdId, invitationId: invitation.id,
                                                       idempotencyKey: self.key(for: action))
        }
        if revoked { store.sentInvitations.update(householdId) { $0.removeAll { $0.id == invitation.id } } }
        return revoked
    }

    /// Leaves the household. The server refuses when the user is the only member or the only role manager.
    func leave() async -> Bool {
        await run(key: "leave") {
            try await self.repository.leave(householdId: self.householdId, idempotencyKey: self.key(for: "leave"))
        } failure: { error in
            if case APIError.conflict = error {
                return String(localized: "You can't leave while you're the only member or the only one who can manage roles. Give someone else that role first, or delete the household.")
            }
            return nil
        }
    }

    func delete() async -> Bool {
        guard let household, canDelete else { return false }
        let action = "delete-\(household.version)"
        return await run(key: action) {
            try await self.repository.delete(householdId: self.householdId, version: household.version,
                                             idempotencyKey: self.key(for: action))
        }
    }

    private func key(for action: String) -> UUID {
        if let key = keys[action] { return key }
        let key = UUID()
        keys[action] = key
        return key
    }

    /// Runs a mutation, keeping its idempotency key until it succeeds so retries are safe.
    private func run(key action: String, marksSaving: Bool = true, _ work: () async throws -> Void,
                     failure: (any Error) -> String? = { _ in nil }) async -> Bool {
        if marksSaving {
            guard !isSaving else { return false }
            isSaving = true
        }
        defer { if marksSaving { isSaving = false } }
        errorMessage = nil
        do {
            try await work()
            keys[action] = nil
            return true
        } catch is CancellationError {
            return false
        } catch {
            errorMessage = failure(error) ?? error.localizedDescription
            return false
        }
    }
}
