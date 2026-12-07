import Foundation

/// The assistant's draft household. Nothing is saved until the user reviews it and creates it.
nonisolated struct HouseholdSuggestionResponse: Decodable, Sendable {
    let name: String
    let description: String
    let roles: [Role]
    let chores: [Chore]
    let explanation: String

    struct Role: Decodable, Sendable {
        let name: String
        let description: String
        let permissions: Set<HouseholdPermission>
        /// Whether the person creating the household gets this role.
        let creator: Bool
    }

    /// Starter chores have no dates: they repeat after each completion, or are done whenever needed.
    struct Chore: Decodable, Sendable {
        let title: String
        let description: String?
        let pattern: ChoreCreationPattern
        let recurrenceUnit: ChoreRecurrenceUnit?
        let recurrenceInterval: Int
    }
}
