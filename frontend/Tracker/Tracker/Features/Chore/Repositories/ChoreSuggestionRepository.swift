import Foundation

nonisolated struct ChoreSuggestionRepository: ChoreSuggestionRepositoryProtocol {
    let apiClient: APIClient
    func suggest(householdId: UUID, description: String, photo: Data?, timeZone: String, idempotencyKey: UUID) async throws -> ChoreSuggestionResponse {
        try await apiClient.request(endpoint: "api/v1/households/\(householdId)/chores/suggestion", method: .post,
            body: ChoreSuggestionRequest(description: description, timeZoneIdentifier: timeZone,
                                         photo: photo.map { .init(mimeType: "image/jpeg", data: $0.base64EncodedString()) }),
            headers: ["Idempotency-Key": idempotencyKey.uuidString.lowercased()])
    }
}
