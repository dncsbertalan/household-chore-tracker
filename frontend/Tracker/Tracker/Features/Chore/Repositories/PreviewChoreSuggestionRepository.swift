import Foundation

struct PreviewChoreSuggestionRepository: ChoreSuggestionRepositoryProtocol {
    func suggest(householdId: UUID, description: String, photo: Data?, timeZone: String, idempotencyKey: UUID) async throws -> ChoreSuggestionResponse {
        ChoreSuggestionResponse(title: "Clean the kitchen", description: "Wipe the counters and sweep the floor.",
                        pattern: .once, recurrenceUnit: nil, recurrenceInterval: 1, scheduledAt: nil,
                        dueAt: nil, assignedMemberIds: [], requiredApprovalCount: 0,
                        explanation: "A simple one-time chore based on your request.")
    }
}
