//
//  ProfileRouter.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 07..
//

import Foundation

enum HouseholdRoute: Hashable {
    case createChore(household: HouseholdResponse)
    case choreDetail(_ choreId: UUID)
    case householdRoles(_ householdId: UUID)
    case householdSettings(_ householdId: UUID)
    /// Every chore of a household, active and done, opened from "See all" on the household screen.
    case householdChores(_ householdId: UUID)
    case invitations
    case householdDetail(_ householdId: UUID)
    case householdMemberDetails(_ member: HouseholdMemberResponse, isCurrentUser: Bool)
}

enum HouseholdSheet: Identifiable, Equatable {
    case createHousehold
    case assistedHousehold
    case createChore(household: HouseholdResponse)
    case assistedChore(household: HouseholdResponse)
    case createHouseholdInvitation(household: HouseholdResponse)

    var id: String {
        switch self {
        case .createChore(let household): return "createChore-\(household.id)"
        case .assistedChore(let household): return "assistedChore-\(household.id)"
        case .createHousehold:
            return "createHousehold"
        case .assistedHousehold:
            return "assistedHousehold"

        case .createHouseholdInvitation(let household):
            return "createHouseholdInvitation-\(household.id)"
        }
    }
}

typealias HouseholdRouter = Router<HouseholdRoute, HouseholdSheet>
