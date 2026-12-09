import Foundation
import OSLog
import SwiftData

/// Where offline changes wait until they are sent, oldest first.
protocol OutboxStore: Sendable {
    func entries() async -> [OutboxEntry]
    func add(_ entry: OutboxEntry) async
    /// Saves a changed entry, such as one with a new attempt count or rebuilt for a newer chore version.
    func update(_ entry: OutboxEntry) async
    func remove(_ id: UUID) async
    func removeAll() async
}

/// `OutboxStore` in the user's `LocalDatabase`, so changes survive the app being closed.
@MainActor
final class SwiftDataOutboxStore: OutboxStore {
    private let database: LocalDatabase
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private static let log = Logger(subsystem: "hu.dncs.Tracker", category: "Outbox")

    init(database: LocalDatabase) {
        self.database = database
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601
    }

    func entries() async -> [OutboxEntry] {
        let descriptor = FetchDescriptor<PendingMutation>(sortBy: [SortDescriptor(\.createdAt)])
        let rows = (try? database.context.fetch(descriptor)) ?? []
        return rows.compactMap(entry(from:))
    }

    func add(_ entry: OutboxEntry) async {
        guard let payload = try? encoder.encode(entry.mutation) else {
            Self.log.error("An offline change couldn't be encoded and was not saved.")
            return
        }
        database.context.insert(PendingMutation(entry: entry, payload: payload))
        database.save()
    }

    func update(_ entry: OutboxEntry) async {
        guard let row = row(entry.id), let payload = try? encoder.encode(entry.mutation) else { return }
        row.kind = entry.mutation.kind.rawValue
        row.payload = payload
        row.baseVersion = entry.baseVersion
        row.idempotencyKey = entry.idempotencyKey
        row.attempts = entry.attempts
        row.lastError = entry.lastError
        database.save()
    }

    func remove(_ id: UUID) async {
        guard let row = row(id) else { return }
        database.context.delete(row)
        database.save()
    }

    func removeAll() async {
        try? database.context.delete(model: PendingMutation.self)
        database.save()
    }

    private func row(_ id: UUID) -> PendingMutation? {
        var descriptor = FetchDescriptor<PendingMutation>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try? database.context.fetch(descriptor).first
    }

    private func entry(from row: PendingMutation) -> OutboxEntry? {
        guard let mutation = try? decoder.decode(OutboxMutation.self, from: row.payload) else { return nil }
        return OutboxEntry(id: row.id, mutation: mutation, householdId: row.householdId, baseVersion: row.baseVersion,
                           idempotencyKey: row.idempotencyKey, createdAt: row.createdAt, attempts: row.attempts,
                           lastError: row.lastError)
    }
}

/// An outbox kept in memory, for previews, tests and signed-out states.
actor InMemoryOutboxStore: OutboxStore {
    private var stored: [OutboxEntry] = []

    init(_ entries: [OutboxEntry] = []) {
        stored = entries
    }

    func entries() -> [OutboxEntry] { stored.sorted { $0.createdAt < $1.createdAt } }
    func add(_ entry: OutboxEntry) { stored.append(entry) }

    func update(_ entry: OutboxEntry) {
        guard let index = stored.firstIndex(where: { $0.id == entry.id }) else { return }
        stored[index] = entry
    }

    func remove(_ id: UUID) { stored.removeAll { $0.id == id } }
    func removeAll() { stored.removeAll() }
}
