//
//  HouseholdInvitationRepositoryProtocol.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 17..
//

import Foundation

nonisolated protocol HouseholdInvitationRepositoryProtocol: Sendable {
    func invite(householdId: UUID, request: InviteHouseholdMemberRequest, idempotencyKey: UUID) async throws
    func accept(invitationId: UUID, idempotencyKey: UUID) async throws
    func decline(invitationId: UUID, idempotencyKey: UUID) async throws
    func getAllCurrentlyActive() async throws -> [HouseholdInvitationResponse]
    /// Invitations a household has sent, in any state. Needs the invite permission.
    func getAll(householdId: UUID) async throws -> [HouseholdInvitationResponse]
    func revoke(householdId: UUID, invitationId: UUID, idempotencyKey: UUID) async throws
}
