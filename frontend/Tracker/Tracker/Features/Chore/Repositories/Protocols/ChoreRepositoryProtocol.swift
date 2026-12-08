import Foundation

nonisolated protocol ChoreRepositoryProtocol: Sendable {
    func delete(choreId: UUID, version: Int64, idempotencyKey: UUID) async throws
    func summary(choreId: UUID) async throws -> ChoreSummaryResponse
    /// Approved completions, newest first, 50 per page. Narrowed to one chore or one household when given.
    func history(choreId: UUID?, householdId: UUID?, page: Int) async throws -> [ChoreHistoryEntryResponse]
    func statistics(householdId: UUID, timeZone: String) async throws -> ChoreStatisticsResponse
    func overview() async throws -> [ChoreResponse]
    func getAll(householdId: UUID) async throws -> [ChoreResponse]
    func get(choreId: UUID) async throws -> ChoreResponse
    func startOccurrence(choreId: UUID, version: Int64, idempotencyKey: UUID) async throws -> ChoreResponse
    func perform(choreId: UUID, action: ChoreAction, request: ChoreActionRequest, idempotencyKey: UUID) async throws -> ChoreResponse
    func update(choreId: UUID, request: UpdateChoreRequest, idempotencyKey: UUID) async throws -> ChoreResponse
    func create(_ request: CreateChoreRequest, idempotencyKey: UUID) async throws
}
