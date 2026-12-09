import Foundation

/// Sends outbox changes to the server.
nonisolated protocol ChoreMutationSending: Sendable {
    /// Sends the change and returns the chore as the server has it afterwards.
    func send(_ mutation: OutboxMutation, idempotencyKey: UUID) async throws -> ChoreResponse
    /// The chore as the server has it now, for deciding what to do after a conflict.
    func latest(choreId: UUID) async throws -> ChoreResponse
}

/// `ChoreMutationSending` through the chore API.
nonisolated struct ChoreMutationSender: ChoreMutationSending {
    let repository: any ChoreRepositoryProtocol

    func send(_ mutation: OutboxMutation, idempotencyKey: UUID) async throws -> ChoreResponse {
        switch mutation {
        case .complete(let choreId, let occurrenceId?, let request):
            return try await repository.perform(choreId: choreId, action: .complete(occurrenceId), request: request,
                                                idempotencyKey: idempotencyKey)

        case .complete(let choreId, nil, _):
            // The occurrence was started offline; `SyncEngine` fills in its server id before sending.
            throw OutboxError.unresolvedOccurrence(choreId)

        case .start(let choreId, let version):
            return try await repository.startOccurrence(choreId: choreId, version: version, idempotencyKey: idempotencyKey)

        case .create(let request):
            try await repository.create(request, idempotencyKey: idempotencyKey)
            return try await repository.get(choreId: request.choreId)
        }
    }

    func latest(choreId: UUID) async throws -> ChoreResponse {
        try await repository.get(choreId: choreId)
    }
}

nonisolated enum OutboxError: Error {
    case unresolvedOccurrence(UUID)
}
