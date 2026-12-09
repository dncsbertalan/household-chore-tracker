//
//  HouseholdResponse.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 18..
//

import Foundation

nonisolated struct HouseholdResponse: Codable, Identifiable, Sendable, Hashable {
    let householdId: UUID
    let name: String
    let description: String?
    var members: [HouseholdMemberResponse]
    let roles: [HouseholdRoleResponse]
    let owner: HouseholdMemberResponse
    var me: HouseholdMemberResponse
    let createdAt: Date
    /// Sent back when editing or deleting the household, so stale changes are rejected.
    var version: Int64 = 0
    /// The household's picture, if it has one.
    var imageUrl: URL? = nil

    var id: UUID { householdId }
}

nonisolated extension HouseholdResponse {
    static var mockData: HouseholdResponse {
        HouseholdResponse(householdId: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
                          name: "Home",
                          description: nil,
                          members: [
                            HouseholdMemberResponse.mockData
                          ],
                          roles: [
                            HouseholdRoleResponse(
                                householdRoleId: UUID(uuidString: "11111111-1111-1111-1111-111111111112")!,
                                householdId: UUID(uuidString: "11111111-1111-1111-1111-111111111112")!, name: "Owner", isSystemRole: false,
                                permissions: HouseholdPermission.allCases, createdAt: .now, updatedAt: .now, version: 1)
                          ],
                          owner: HouseholdMemberResponse.mockData,
                          me: HouseholdMemberResponse.mockData,
                          createdAt: .now
        )
    }
}
