import Foundation

/// How a chore looks right after an offline change, before the server has seen it.
///
/// The chore's version is left as it was: when the server's copy arrives it replaces this one, so the server always
/// has the last word. Actions are switched off until then, so nothing builds on a change that may still be refused.
nonisolated enum OptimisticChoreUpdates {
    /// The current occurrence submitted by `memberId`: done, or waiting for approval when the chore needs it.
    static func completed(_ chore: ChoreResponse, by memberId: UUID?, at date: Date) -> ChoreResponse {
        guard let occurrence = chore.occurrence else { return chore }

        let approvals = occurrence.requiredApprovalCount ?? chore.requiredApprovalCount
        let needsApproval = approvals > 0
        let completion = ChoreResponse.Completion(
            choreCompletionId: UUID(), choreOccurrenceId: occurrence.id, submittedAt: date,
            completedByHouseholdMemberId: memberId, requiredApprovalCount: approvals, approvals: [],
            status: needsApproval ? "AWAITING_APPROVAL" : "APPROVED", version: 0)

        var updated = chore
        updated.occurrence = occurrence.with(status: needsApproval ? .awaitingApproval : .completed)
        updated.completions = [completion] + (chore.completions ?? [])
        updated.actions = .init(canCreateOccurrence: false)
        return updated
    }

    /// An on-demand chore with a new open occurrence. Its id is a placeholder until the server makes the real one.
    static func started(_ chore: ChoreResponse, at date: Date) -> ChoreResponse {
        var updated = chore
        updated.occurrence = .init(choreOccurrenceId: UUID(), title: chore.title, assignedMemberIds: chore.assignedMemberIds,
                                   createdAt: date, requiredApprovalCount: chore.requiredApprovalCount,
                                   scheduledAt: nil, dueAt: nil, occurrenceStatus: .pending)
        updated.actions = .init(canCreateOccurrence: false, canComplete: chore.actions?.canCreateOccurrence == true)
        return updated
    }

    /// The chore a create request will make, so it shows in the lists straight away.
    static func created(from request: CreateChoreRequest, in household: HouseholdResponse, at date: Date) -> ChoreResponse {
        let assigned = household.members.filter { request.assignedMemberIds.contains($0.id) }
        let me = household.me
        let mayComplete = me.householdRole.permissions.contains(.choreComplete)
            && (request.assignedMemberIds.isEmpty || request.assignedMemberIds.contains(me.id))
        let occurrence = request.choreOccurrenceId.map {
            ChoreResponse.Occurrence(choreOccurrenceId: $0, title: request.title, assignedMemberIds: request.assignedMemberIds,
                                     createdAt: date, requiredApprovalCount: request.requiredApprovalCount,
                                     scheduledAt: request.scheduledAt, dueAt: request.dueAt, occurrenceStatus: .pending)
        }
        let schedule = ChoreResponse.Schedule(scheduleType: request.pattern.rawValue, recurrenceUnit: request.recurrenceUnit,
                                              recurrenceInterval: request.recurrenceInterval, startsAt: request.scheduledAt,
                                              timeZoneIdentifier: request.timeZoneIdentifier)

        return ChoreResponse(choreId: request.choreId, householdId: request.householdId, title: request.title,
                             description: request.description, createdAt: date, assignedMembers: assigned,
                             assignedMemberIds: request.assignedMemberIds, requiredApprovalCount: request.requiredApprovalCount,
                             completions: [], schedule: schedule, occurrence: occurrence, occurrences: occurrence.map { [$0] },
                             actions: .init(canCreateOccurrence: request.pattern == .onDemand && mayComplete,
                                            canComplete: occurrence != nil && mayComplete))
    }
}

private extension ChoreResponse.Occurrence {
    func with(status: ChoreResponse.Status) -> ChoreResponse.Occurrence {
        .init(choreOccurrenceId: choreOccurrenceId, title: title, assignedMemberIds: assignedMemberIds, createdAt: createdAt,
              requiredApprovalCount: requiredApprovalCount, scheduledAt: scheduledAt, dueAt: dueAt,
              occurrenceStatus: status, version: version)
    }
}
