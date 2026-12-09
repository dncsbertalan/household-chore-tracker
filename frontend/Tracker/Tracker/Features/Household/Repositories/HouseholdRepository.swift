//
//  HouseholdRepository.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 17..
//

import Foundation
import UniformTypeIdentifiers

nonisolated struct HouseholdRepository: HouseholdRepositoryProtocol {
    private let apiClient: APIClient
    
    init(apiClient: APIClient) {
        self.apiClient = apiClient
    }
    
    func assignRole(householdId: UUID, memberId: UUID, request: AssignHouseholdRoleRequest, idempotencyKey: UUID) async throws -> HouseholdResponse {
        let response: HouseholdRolesResponse = try await apiClient.request(
            endpoint: "api/v1/households/\(householdId)/members/\(memberId)/role",
            method: .put, body: request,
            headers: ["Idempotency-Key": idempotencyKey.uuidString.lowercased()]
        )
        return response.household
    }

    func updateNickname(householdId: UUID, memberId: UUID, request: UpdateMemberNicknameRequest, idempotencyKey: UUID) async throws -> HouseholdMemberResponse {
        try await apiClient.request(endpoint: "api/v1/households/\(householdId)/members/\(memberId)/nickname",
            method: .put, body: request, headers: ["Idempotency-Key": idempotencyKey.uuidString.lowercased()])
    }

    func create(_ request: CreateHouseholdRequest, idempotencyKey: UUID) async throws {
        try await apiClient.request(
            endpoint: "api/v1/households", method: .post, body: request,
            headers: ["Idempotency-Key": idempotencyKey.uuidString.lowercased()]
        )
    }

    func get(householdId: UUID) async throws -> HouseholdResponse {
        try await apiClient.request(endpoint: "api/v1/households/\(householdId)")
    }

    func getSummaries() async throws -> [HouseholdSummaryResponse] {
        try await apiClient.request(endpoint: "api/v1/households/summaries")
    }

    func update(householdId: UUID, request: UpdateHouseholdRequest, idempotencyKey: UUID) async throws -> HouseholdResponse {
        try await apiClient.request(endpoint: "api/v1/households/\(householdId)", method: .put, body: request,
                                    headers: ["Idempotency-Key": idempotencyKey.uuidString.lowercased()])
    }

    func delete(householdId: UUID, version: Int64, idempotencyKey: UUID) async throws {
        try await apiClient.request(endpoint: "api/v1/households/\(householdId)", method: .delete,
                                    queryItems: [URLQueryItem(name: "version", value: String(version)),
                                                 URLQueryItem(name: "confirmed", value: "true")],
                                    headers: ["Idempotency-Key": idempotencyKey.uuidString.lowercased()])
    }

    func removeMember(householdId: UUID, memberId: UUID, version: Int64, idempotencyKey: UUID) async throws {
        try await apiClient.request(endpoint: "api/v1/households/\(householdId)/members/\(memberId)", method: .delete,
                                    queryItems: [URLQueryItem(name: "version", value: String(version))],
                                    headers: ["Idempotency-Key": idempotencyKey.uuidString.lowercased()])
    }

    func updateImage(householdId: UUID, jpeg: Data) async throws -> HouseholdResponse {
        try await apiClient.uploadImage(jpeg, type: .jpeg, endpoint: "api/v1/households/\(householdId)/image", method: .put)
    }

    func removeImage(householdId: UUID) async throws -> HouseholdResponse {
        try await apiClient.request(endpoint: "api/v1/households/\(householdId)/image", method: .delete)
    }

    func leave(householdId: UUID, idempotencyKey: UUID) async throws {
        try await apiClient.request(endpoint: "api/v1/households/\(householdId)/leave", method: .post,
                                    headers: ["Idempotency-Key": idempotencyKey.uuidString.lowercased()])
    }
}
