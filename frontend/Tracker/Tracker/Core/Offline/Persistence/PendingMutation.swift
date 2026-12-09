import Foundation
import SwiftData

/// A change made offline that still has to reach the server. See `OutboxEntry` for the app-facing value.
@Model
final class PendingMutation {
    #Index<PendingMutation>([\.createdAt])

    @Attribute(.unique) var id: UUID
    /// `OutboxMutation.Kind` raw value, kept separately so the outbox can be queried without decoding.
    var kind: String
    var choreId: UUID
    var householdId: UUID
    /// The encoded `OutboxMutation`.
    var payload: Data
    /// The chore version the change was made against.
    var baseVersion: Int64
    /// Sent with every attempt, so a request that reached the server before the app lost the answer isn't applied twice.
    var idempotencyKey: UUID
    var createdAt: Date
    var attempts: Int
    var lastError: String?

    init(entry: OutboxEntry, payload: Data) {
        id = entry.id
        kind = entry.mutation.kind.rawValue
        choreId = entry.mutation.choreId
        householdId = entry.householdId
        self.payload = payload
        baseVersion = entry.baseVersion
        idempotencyKey = entry.idempotencyKey
        createdAt = entry.createdAt
        attempts = entry.attempts
        lastError = entry.lastError
    }
}
