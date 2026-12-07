import Foundation

nonisolated protocol HouseholdRoleRepositoryProtocol: Sendable {
    func create(householdId: UUID, request: SaveHouseholdRoleRequest, idempotencyKey: UUID) async throws -> HouseholdRolesResponse
    func get(householdId: UUID) async throws -> HouseholdRolesResponse
    func update(householdId: UUID, roleId: UUID, request: UpdateHouseholdRoleRequest, idempotencyKey: UUID) async throws -> HouseholdRolesResponse
    /// Deletes an unused role. The server refuses roles still held by members or pending invitations.
    func delete(householdId: UUID, roleId: UUID, version: Int64, idempotencyKey: UUID) async throws -> HouseholdRolesResponse
}
