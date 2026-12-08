import Foundation

nonisolated struct ChoreRepository: ChoreRepositoryProtocol {
    let apiClient: APIClient

    func getAll(householdId: UUID) async throws -> [ChoreResponse] {
        try await apiClient.request(endpoint: "api/v1/households/\(householdId)/chores")
    }

    func delete(choreId: UUID, version: Int64, idempotencyKey: UUID) async throws {
        try await apiClient.request(endpoint: "api/v1/chores/\(choreId)", method: .delete,
            queryItems: [.init(name: "version", value: String(version)), .init(name: "confirmed", value: "true")],
            headers: ["Idempotency-Key": idempotencyKey.uuidString.lowercased()])
    }

    func summary(choreId: UUID) async throws -> ChoreSummaryResponse {
        try await apiClient.request(endpoint: "api/v1/chores/\(choreId)/summary")
    }

    func history(choreId: UUID?, householdId: UUID?, page: Int) async throws -> [ChoreHistoryEntryResponse] {
        var items = [URLQueryItem(name: "page", value: String(page))]
        if let choreId { items.append(.init(name: "choreId", value: choreId.uuidString)) }
        if let householdId { items.append(.init(name: "householdId", value: householdId.uuidString)) }
        return try await apiClient.request(endpoint: "api/v1/chores/history", queryItems: items)
    }

    func statistics(householdId: UUID, timeZone: String) async throws -> ChoreStatisticsResponse {
        try await apiClient.request(endpoint: "api/v1/households/\(householdId)/chores/statistics",
                                    queryItems: [.init(name: "timeZone", value: timeZone)])
    }

    func overview() async throws -> [ChoreResponse] {
        try await apiClient.request(endpoint: "api/v1/chores/overview")
    }

    func get(choreId: UUID) async throws -> ChoreResponse {
        try await apiClient.request(endpoint: "api/v1/chores/\(choreId)")
    }

    func startOccurrence(choreId: UUID, version: Int64, idempotencyKey: UUID) async throws -> ChoreResponse {
        try await apiClient.request(endpoint: "api/v1/chores/\(choreId)/occurrences", method: .post,
                                    body: StartChoreOccurrenceRequest(version: version),
                                    headers: ["Idempotency-Key": idempotencyKey.uuidString.lowercased()])
    }

    func perform(choreId: UUID, action: ChoreAction, request: ChoreActionRequest, idempotencyKey: UUID) async throws -> ChoreResponse {
        try await apiClient.request(endpoint: "api/v1/chores/\(choreId)/\(action.path)", method: .post,
                                    body: request, headers: ["Idempotency-Key": idempotencyKey.uuidString.lowercased()])
    }

    func update(choreId: UUID, request: UpdateChoreRequest, idempotencyKey: UUID) async throws -> ChoreResponse {
        try await apiClient.request(endpoint: "api/v1/chores/\(choreId)", method: .put,
                                    body: request, headers: ["Idempotency-Key": idempotencyKey.uuidString.lowercased()])
    }

    func create(_ request: CreateChoreRequest, idempotencyKey: UUID) async throws {
        try await apiClient.request(endpoint: "api/v1/chores", method: .post, body: request,
                                    headers: ["Idempotency-Key": idempotencyKey.uuidString.lowercased()])
    }
}
