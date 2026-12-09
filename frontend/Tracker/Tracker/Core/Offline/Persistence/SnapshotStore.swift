import Foundation
import SwiftData

/// Saves encoded cache entries on the device.
@MainActor
protocol SnapshotStore: AnyObject {
    func snapshots(kind: String) -> [(key: String, payload: Data, fetchedAt: Date)]
    func save(kind: String, key: String, payload: Data, fetchedAt: Date)
    func remove(kind: String, key: String)
}

/// `SnapshotStore` backed by the user's `LocalDatabase`.
@MainActor
final class SwiftDataSnapshotStore: SnapshotStore {
    private let database: LocalDatabase

    init(database: LocalDatabase) {
        self.database = database
    }

    func snapshots(kind: String) -> [(key: String, payload: Data, fetchedAt: Date)] {
        let descriptor = FetchDescriptor<CachedSnapshot>(predicate: #Predicate { $0.kind == kind })
        let rows = (try? database.context.fetch(descriptor)) ?? []
        return rows.map { ($0.key, $0.payload, $0.fetchedAt) }
    }

    func save(kind: String, key: String, payload: Data, fetchedAt: Date) {
        if let existing = snapshot(kind: kind, key: key) {
            existing.payload = payload
            existing.fetchedAt = fetchedAt
        } else {
            database.context.insert(CachedSnapshot(kind: kind, key: key, payload: payload, fetchedAt: fetchedAt))
        }
        database.save()
    }

    func remove(kind: String, key: String) {
        guard let existing = snapshot(kind: kind, key: key) else { return }
        database.context.delete(existing)
        database.save()
    }

    private func snapshot(kind: String, key: String) -> CachedSnapshot? {
        let id = CachedSnapshot.id(kind: kind, key: key)
        var descriptor = FetchDescriptor<CachedSnapshot>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try? database.context.fetch(descriptor).first
    }
}
