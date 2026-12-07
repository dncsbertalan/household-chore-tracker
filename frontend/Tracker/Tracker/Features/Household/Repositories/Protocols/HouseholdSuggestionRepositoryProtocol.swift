import Foundation

nonisolated protocol HouseholdSuggestionRepositoryProtocol: Sendable {
    func suggest(_ request: HouseholdSuggestionRequest, idempotencyKey: UUID) async throws -> HouseholdSuggestionResponse
}
