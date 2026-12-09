import Foundation

/// Why an offline change was given up. The server's state always wins.
nonisolated enum SyncDropReason: Sendable, Equatable {
    /// Someone else already completed the occurrence; the member id says who, when the server tells.
    case completedByOther(memberId: UUID?)
    /// The chore was started already, so starting it again isn't needed.
    case alreadyStarted
    /// The chore changed in a way the offline change no longer fits, for example a new occurrence.
    case choreChanged
    /// The chore or its household is gone, or the user is no longer a member.
    case removed
    /// The user's role no longer allows the change.
    case notAllowed
    /// The server refused the change, with its explanation when it sent one.
    case rejected(String?)
}

/// What to do with an offline change the server answered with a conflict.
nonisolated enum SyncResolution: Sendable, Equatable {
    /// Send the change again, rebuilt against the chore's current version.
    case retry(OutboxMutation, baseVersion: Int64)
    case drop(SyncDropReason)
}

/// Decides, from the chore as the server has it now, whether an offline change can still be made.
nonisolated enum SyncConflictPolicy {
    static func resolve(_ mutation: OutboxMutation, latest chore: ChoreResponse) -> SyncResolution {
        switch mutation {
        case .complete(_, let occurrenceId, let request):
            resolveCompletion(of: occurrenceId, request: request, latest: chore)
        case .start:
            resolveStart(latest: chore)
        case .create:
            .drop(.rejected(nil))
        }
    }

    /// A completion is sent again only for the same occurrence, still open. When the occurrence was started offline
    /// (`occurrenceId` nil) the chore's current open occurrence is the one that start created.
    private static func resolveCompletion(of occurrenceId: UUID?, request: ChoreActionRequest,
                                          latest chore: ChoreResponse) -> SyncResolution {
        if let occurrenceId, let completion = chore.completions?.first(where: {
            $0.choreOccurrenceId == occurrenceId && $0.status != "REJECTED"
        }) {
            return .drop(.completedByOther(memberId: completion.completedByHouseholdMemberId))
        }

        guard let occurrence = chore.occurrence,
              occurrenceId == nil || occurrence.id == occurrenceId,
              occurrence.occurrenceStatus == .pending || occurrence.occurrenceStatus == .inProgress,
              chore.actions?.canComplete == true else {
            return .drop(.choreChanged)
        }

        let rebuilt = ChoreActionRequest(version: chore.version, occurrenceVersion: occurrence.version,
                                         completionVersion: nil, completedAt: request.completedAt)
        return .retry(.complete(choreId: chore.id, occurrenceId: occurrence.id, request: rebuilt), baseVersion: chore.version)
    }

    private static func resolveStart(latest chore: ChoreResponse) -> SyncResolution {
        guard chore.actions?.canCreateOccurrence == true else { return .drop(.alreadyStarted) }
        return .retry(.start(choreId: chore.id, version: chore.version), baseVersion: chore.version)
    }
}
