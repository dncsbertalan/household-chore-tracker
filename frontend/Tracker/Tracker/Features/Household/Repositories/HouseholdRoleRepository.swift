import Foundation

nonisolated struct HouseholdRoleRepository: HouseholdRoleRepositoryProtocol {
    let apiClient: APIClient
    
    func create(householdId: UUID, request: SaveHouseholdRoleRequest, idempotencyKey: UUID) async throws -> HouseholdRolesResponse {
        try await apiClient.request(endpoint: "api/v1/households/\(householdId)/roles", method: .post,
                                    body: request, headers: ["Idempotency-Key": idempotencyKey.uuidString.lowercased()])
    }

    func get(householdId: UUID) async throws -> HouseholdRolesResponse {
        try await apiClient.request(endpoint: "api/v1/households/\(householdId)/roles")
    }
    
    func update(householdId: UUID, roleId: UUID, request: UpdateHouseholdRoleRequest, idempotencyKey: UUID) async throws -> HouseholdRolesResponse {
        try await apiClient.request(endpoint: "api/v1/households/\(householdId)/roles/\(roleId)", method: .put,
                                    body: request, headers: ["Idempotency-Key": idempotencyKey.uuidString.lowercased()])
    }

    func delete(householdId: UUID, roleId: UUID, version: Int64, idempotencyKey: UUID) async throws -> HouseholdRolesResponse {
        try await apiClient.request(endpoint: "api/v1/households/\(householdId)/roles/\(roleId)", method: .delete,
                                    queryItems: [URLQueryItem(name: "version", value: String(version))],
                                    headers: ["Idempotency-Key": idempotencyKey.uuidString.lowercased()])
    }
}
