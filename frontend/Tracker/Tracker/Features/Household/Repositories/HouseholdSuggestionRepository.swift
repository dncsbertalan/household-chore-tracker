import Foundation

nonisolated struct HouseholdSuggestionRepository: HouseholdSuggestionRepositoryProtocol {
    let apiClient: APIClient

    func suggest(_ request: HouseholdSuggestionRequest, idempotencyKey: UUID) async throws -> HouseholdSuggestionResponse {
        try await apiClient.request(endpoint: "api/v1/households/suggestion", method: .post, body: request,
                                    headers: ["Idempotency-Key": idempotencyKey.uuidString.lowercased()])
    }
}

nonisolated struct PreviewHouseholdSuggestionRepository: HouseholdSuggestionRepositoryProtocol {
    func suggest(_ request: HouseholdSuggestionRequest, idempotencyKey: UUID) async throws -> HouseholdSuggestionResponse {
        try await Task.sleep(for: .seconds(3))
        let all = Set(HouseholdPermission.allCases)
        return HouseholdSuggestionResponse(
            name: "The Sunny Nest", description: "A family of four with a dog, sharing the load so weekends stay free.",
            roles: [
                .init(name: "Parent", description: "Plans the week and approves finished chores.", permissions: all, creator: true),
                .init(name: "Teen", description: "Takes on regular chores and can add new ones.",
                      permissions: [.memberView, .choreCreate, .choreComplete], creator: false),
                .init(name: "Kid", description: "Helps with small, fun tasks.", permissions: [.memberView, .choreComplete], creator: false),
            ],
            chores: [
                .init(title: "Walk the dog", description: "A 20-minute walk around the block.", pattern: .afterCompletion,
                      recurrenceUnit: .day, recurrenceInterval: 1),
                .init(title: "Empty the dishwasher", description: nil, pattern: .afterCompletion, recurrenceUnit: .day, recurrenceInterval: 1),
                .init(title: "Tidy the kids' room", description: "Toys back in their boxes.", pattern: .afterCompletion,
                      recurrenceUnit: .day, recurrenceInterval: 2),
                .init(title: "Vacuum the living room", description: nil, pattern: .afterCompletion, recurrenceUnit: .week, recurrenceInterval: 1),
                .init(title: "Change the bed sheets", description: nil, pattern: .afterCompletion, recurrenceUnit: .week, recurrenceInterval: 2),
                .init(title: "Fix something broken", description: nil, pattern: .onDemand, recurrenceUnit: nil, recurrenceInterval: 1),
            ],
            explanation: "With young kids and a dog, daily routines matter most. Kids get simple tasks they can finish on their own.")
    }
}
