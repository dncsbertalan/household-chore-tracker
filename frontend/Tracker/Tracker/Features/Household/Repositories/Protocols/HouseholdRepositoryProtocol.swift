//
//  HouseholdRepositoryProtocol.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 17..
//

import Foundation

nonisolated protocol HouseholdRepositoryProtocol: Sendable {
    func assignRole(householdId: UUID, memberId: UUID, request: AssignHouseholdRoleRequest, idempotencyKey: UUID) async throws -> HouseholdResponse
    func updateNickname(householdId: UUID, memberId: UUID, request: UpdateMemberNicknameRequest, idempotencyKey: UUID) async throws -> HouseholdMemberResponse
    func create(_ request: CreateHouseholdRequest, idempotencyKey: UUID) async throws
    func get(householdId: UUID) async throws -> HouseholdResponse
    func getSummaries() async throws -> [HouseholdSummaryResponse]
    func update(householdId: UUID, request: UpdateHouseholdRequest, idempotencyKey: UUID) async throws -> HouseholdResponse
    /// Deletes the household and all of its data. `version` must match the household the user confirmed.
    func delete(householdId: UUID, version: Int64, idempotencyKey: UUID) async throws
    func removeMember(householdId: UUID, memberId: UUID, version: Int64, idempotencyKey: UUID) async throws
    /// Sets the household's picture to a JPEG, replacing any earlier one.
    func updateImage(householdId: UUID, jpeg: Data) async throws -> HouseholdResponse
    func removeImage(householdId: UUID) async throws -> HouseholdResponse
    /// Ends the current user's own membership.
    func leave(householdId: UUID, idempotencyKey: UUID) async throws
}
