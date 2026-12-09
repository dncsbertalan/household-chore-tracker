//
//  HouseholdSummaryResponse.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 17..
//

import Foundation

nonisolated struct HouseholdSummaryResponse: Codable, Identifiable, Sendable {
    let householdId: UUID
    let name: String
    let description: String?
    let members: [HouseholdMemberResponse]
    /// The household's picture, if it has one.
    var imageUrl: URL? = nil

    var id: UUID { householdId }
}
