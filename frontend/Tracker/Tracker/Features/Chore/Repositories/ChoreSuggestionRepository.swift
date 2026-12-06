import Foundation

nonisolated struct ChoreSuggestionRepository: ChoreSuggestionRepositoryProtocol {
    let apiClient: APIClient
    private struct Photo: Encodable { let mimeType: String; let data: String }
    private struct Request: Encodable { let description: String; let timeZoneIdentifier: String; let photo: Photo? }
    func suggest(householdId: UUID, description: String, photo: Data?, timeZone: String, idempotencyKey: UUID) async throws -> ChoreSuggestion {
        try await apiClient.request(endpoint: "api/v1/households/\(householdId)/chores/suggestion", method: .post,
            body: Request(description: description, timeZoneIdentifier: timeZone,
                          photo: photo.map { Photo(mimeType: "image/jpeg", data: $0.base64EncodedString()) }),
            headers: ["Idempotency-Key": idempotencyKey.uuidString.lowercased()])
    }
}
