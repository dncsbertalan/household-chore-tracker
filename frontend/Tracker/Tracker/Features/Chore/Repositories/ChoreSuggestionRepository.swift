import Foundation

nonisolated struct ChoreSuggestionRepository: ChoreSuggestionRepositoryProtocol {
    let apiClient: APIClient
    private struct Request: Encodable { let description: String; let timeZoneIdentifier: String }
    func suggest(householdId: UUID, description: String, timeZone: String, idempotencyKey: UUID) async throws -> ChoreSuggestion {
        try await apiClient.request(endpoint: "api/v1/households/\(householdId)/chores/suggestion", method: .post,
            body: Request(description: description, timeZoneIdentifier: timeZone),
            headers: ["Idempotency-Key": idempotencyKey.uuidString.lowercased()])
    }
}
