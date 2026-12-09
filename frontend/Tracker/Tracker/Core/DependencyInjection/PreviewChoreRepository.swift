import Foundation

nonisolated struct PreviewChoreRepository: ChoreRepositoryProtocol {
    func delete(choreId: UUID, version: Int64, idempotencyKey: UUID) async throws {}
    var detailFixture: ChoreSummaryResponse?
    var detailLoadError: APIError?
    var detailLoadDelay: Duration?

    func summary(choreId: UUID) async throws -> ChoreSummaryResponse {
        if let detailLoadDelay { try await Task.sleep(for: detailLoadDelay) }
        if let detailLoadError { throw detailLoadError }
        if let detailFixture { return detailFixture }
        return try await .init(chore: get(choreId: choreId), recent: [], total: 0)
    }

    func history(choreId: UUID?, householdId: UUID?, page: Int) async throws -> [ChoreHistoryEntryResponse] {
        guard let householdId, page == 0 else { return [] }
        let members = PreviewHouseholdRepository.mockedData[0].members
        let titles = ["Water the basil", "Take out the recycling", "Run the dishwasher", "Clean the windows", "Replace the filter"]
        return titles.enumerated().map { index, title in
            let member = members[index % members.count]
            return ChoreHistoryEntryResponse(choreId: UUID(), completionId: UUID(),
                                             memberName: member.nickname ?? "\(member.firstName) \(member.lastName)",
                                             householdId: householdId, memberId: member.id, title: title,
                                             submittedAt: .now.addingTimeInterval(-Double(index * index) * 86_400 - 3_600))
        }
    }

    func statistics(householdId: UUID, timeZone: String) async throws -> ChoreStatisticsResponse {
        .init(firstWeek: "2026-10-12", buckets: [])
    }

    func overview() async throws -> [ChoreResponse] {
        let household = PreviewHouseholdRepository.mockedData[0]
        func item(_ title: String, _ pattern: String?, _ status: ChoreResponse.Status?, due: Date? = nil) -> ChoreResponse {
            let schedule = pattern.map { ChoreResponse.Schedule(scheduleType: $0, recurrenceUnit: $0 == "ON_DEMAND" ? nil : .week, recurrenceInterval: 1) }
            let occurrence = status.map { ChoreResponse.Occurrence(choreOccurrenceId: UUID(), scheduledAt: nil, dueAt: due, occurrenceStatus: $0) }
            var chore = ChoreResponse(choreId: UUID(), householdId: household.id, title: title, description: nil,
                schedule: schedule, occurrence: occurrence, actions: .init(canCreateOccurrence: status == nil, canComplete: status == .pending))
            if status == .awaitingApproval, let occurrence {
                chore.requiredApprovalCount = 2
                chore.completions = [.init(choreCompletionId: UUID(), choreOccurrenceId: occurrence.id,
                    submittedAt: .now, requiredApprovalCount: 2, approvals: [], status: "AWAITING_APPROVAL", version: 0)]
            }
            return chore
        }
        return [item("Water the basil", nil, .pending, due: .now.addingTimeInterval(-3600)),
                item("Take out the recycling", "FIXED", .pending, due: .now.addingTimeInterval(172800)),
                item("Clean the windows", "ON_DEMAND", nil),
                item("Run the dishwasher", "ON_DEMAND", .pending),
                item("Replace the filter", "AFTER_COMPLETION", .awaitingApproval)]
    }

    func getAll(householdId: UUID) async throws -> [ChoreResponse] {
        let members = PreviewHouseholdRepository.mockedData[0].members
        return try await overview().enumerated().map { index, chore in
            var chore = chore
            if index % 2 == 0, let member = members.first {
                chore.assignedMemberIds = [member.id]
                chore.assignedMembers = [member]
            }
            return chore
        }
    }

    func get(choreId: UUID) async throws -> ChoreResponse {
        ChoreResponse(choreId: choreId, householdId: PreviewHouseholdRepository.mockedData[0].id,
                      title: "Take out the recycling", description: nil,
                      assignedMembers: PreviewHouseholdRepository.mockedData[0].members,
                      schedule: .init(scheduleType: "ON_DEMAND", recurrenceUnit: nil, recurrenceInterval: 1),
                      actions: .init(canCreateOccurrence: true))
    }

    func startOccurrence(choreId: UUID, version: Int64, idempotencyKey: UUID) async throws -> ChoreResponse {
        var chore = try await get(choreId: choreId)
        chore.occurrence = .init(choreOccurrenceId: UUID(), scheduledAt: nil, dueAt: nil, occurrenceStatus: .pending)
        chore.occurrences = [chore.occurrence!]
        chore.actions = .init(canCreateOccurrence: false)
        return chore
    }

    func perform(choreId: UUID, action: ChoreAction, request: ChoreActionRequest, idempotencyKey: UUID) async throws -> ChoreResponse {
        var chore = try await get(choreId: choreId)
        let status: ChoreResponse.Status
        switch action { case .reject: status = .pending; default: status = .completed }
        chore.occurrence = .init(choreOccurrenceId: UUID(), scheduledAt: nil, dueAt: nil, occurrenceStatus: status)
        return chore
    }

    func update(choreId: UUID, request: UpdateChoreRequest, idempotencyKey: UUID) async throws -> ChoreResponse {
        var chore = try await get(choreId: choreId)
        chore.assignedMemberIds = request.assignedMemberIds
        chore.assignedMembers = PreviewHouseholdRepository.mockedData[0].members.filter { request.assignedMemberIds.contains($0.id) }
        return chore
    }

    func create(_ request: CreateChoreRequest, idempotencyKey: UUID) async throws {}
}
