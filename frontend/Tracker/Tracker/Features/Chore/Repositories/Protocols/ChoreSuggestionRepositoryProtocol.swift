import Foundation

nonisolated protocol ChoreSuggestionRepositoryProtocol: Sendable {
    /// - Parameter photo: An optional JPEG of the task. The assistant drafts from it together with the description.
    func suggest(householdId: UUID, description: String, photo: Data?, timeZone: String, idempotencyKey: UUID) async throws -> ChoreSuggestionResponse
}
