import Foundation

/// A chore change that can be made offline and sent later.
nonisolated enum OutboxMutation: Codable, Sendable, Equatable {
    /// Completes an occurrence. `occurrenceId` is nil when the occurrence was itself started offline and its server
    /// id isn't known yet; the chore's current occurrence is used once it is.
    case complete(choreId: UUID, occurrenceId: UUID?, request: ChoreActionRequest)
    /// Starts an on-demand chore.
    case start(choreId: UUID, version: Int64)
    /// Creates a chore; the request carries the chore's client-made id.
    case create(CreateChoreRequest)

    nonisolated enum Kind: String, Sendable {
        case complete, start, create
    }

    var kind: Kind {
        switch self {
        case .complete: .complete
        case .start: .start
        case .create: .create
        }
    }

    var choreId: UUID {
        switch self {
        case .complete(let choreId, _, _), .start(let choreId, _): choreId
        case .create(let request): request.choreId
        }
    }
}

/// A change waiting in the outbox.
nonisolated struct OutboxEntry: Identifiable, Sendable, Equatable {
    let id: UUID
    var mutation: OutboxMutation
    let householdId: UUID
    /// The chore version the change was made against.
    var baseVersion: Int64
    /// Reused on every attempt, so the server applies the change once even if an answer was lost.
    var idempotencyKey: UUID
    let createdAt: Date
    var attempts: Int
    var lastError: String?

    init(id: UUID = UUID(), mutation: OutboxMutation, householdId: UUID, baseVersion: Int64,
         idempotencyKey: UUID = UUID(), createdAt: Date = .now, attempts: Int = 0, lastError: String? = nil) {
        self.id = id
        self.mutation = mutation
        self.householdId = householdId
        self.baseVersion = baseVersion
        self.idempotencyKey = idempotencyKey
        self.createdAt = createdAt
        self.attempts = attempts
        self.lastError = lastError
    }

    /// The same change made again against a newer chore. A new key: the server never applied the old attempt.
    func retried(as mutation: OutboxMutation, baseVersion: Int64) -> OutboxEntry {
        OutboxEntry(id: id, mutation: mutation, householdId: householdId, baseVersion: baseVersion,
                    createdAt: createdAt, attempts: attempts)
    }
}
