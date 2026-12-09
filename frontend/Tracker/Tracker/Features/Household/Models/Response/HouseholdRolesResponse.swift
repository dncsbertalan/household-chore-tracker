import Foundation

nonisolated struct HouseholdRolesResponse: Codable, Sendable {
    let household: HouseholdResponse
    let actions: Actions
    
    struct Actions: Codable, Sendable {
        let canView: Bool
        let canUpdate: Bool
        var canCreate = false
        var canDelete = false
    }
}
