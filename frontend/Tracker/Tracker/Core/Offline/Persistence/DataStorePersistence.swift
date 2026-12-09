import Foundation

/// Keeps a copy of the store's households and active chores on the device.
///
/// At sign-in the saved copy is loaded back as stale entries, so screens open with data even without a connection
/// and refresh once the server can be reached. Every later write to those caches is saved again. History and
/// statistics aren't kept: they are only shown while online.
@MainActor
final class DataStorePersistence {
    private let snapshots: any SnapshotStore
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(snapshots: any SnapshotStore) {
        self.snapshots = snapshots

        encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
    }

    /// Loads the saved copy into the store and keeps saving its changes from now on.
    func attach(to store: DataStore) {
        bind(store.households, kind: "household", key: UUIDKey.self)
        bind(store.householdSummaries, kind: "householdSummaries", key: AllKey.self)
        bind(store.roles, kind: "roles", key: UUIDKey.self)
        bind(store.householdChores, kind: "householdChores", key: UUIDKey.self)
        bind(store.choreOverview, kind: "choreOverview", key: AllKey.self)
        bind(store.choreSummaries, kind: "choreSummary", key: UUIDKey.self)
    }

    /// Stops saving, for example after sign-out; the copy on disk is left to the caller.
    func detach(from store: DataStore) {
        store.households.onChange = nil
        store.householdSummaries.onChange = nil
        store.roles.onChange = nil
        store.householdChores.onChange = nil
        store.choreOverview.onChange = nil
        store.choreSummaries.onChange = nil
    }

    private func bind<Key, Value: Codable, Coding: CacheKeyCoding>(
        _ cache: DataCache<Key, Value>, kind: String, key coding: Coding.Type
    ) where Coding.Key == Key {
        for saved in snapshots.snapshots(kind: kind) {
            guard let key = coding.decode(saved.key),
                  let value = try? decoder.decode(Value.self, from: saved.payload) else { continue }
            cache.restore(value, for: key, fetchedAt: saved.fetchedAt)
        }

        cache.onChange = { [weak self] key, value in
            self?.save(value, kind: kind, key: coding.encode(key))
        }
    }

    private func save<Value: Encodable>(_ value: Value?, kind: String, key: String) {
        guard let value else {
            snapshots.remove(kind: kind, key: key)
            return
        }
        guard let payload = try? encoder.encode(value) else { return }
        snapshots.save(kind: kind, key: key, payload: payload, fetchedAt: .now)
    }
}

/// Turns a cache key into the text saved next to its value, and back.
nonisolated protocol CacheKeyCoding {
    associatedtype Key
    static func encode(_ key: Key) -> String
    static func decode(_ text: String) -> Key?
}

nonisolated enum UUIDKey: CacheKeyCoding {
    static func encode(_ key: UUID) -> String { key.uuidString }
    static func decode(_ text: String) -> UUID? { UUID(uuidString: text) }
}

nonisolated enum AllKey: CacheKeyCoding {
    static func encode(_ key: DataStore.All) -> String { "all" }
    static func decode(_ text: String) -> DataStore.All? { text == "all" ? .all : nil }
}
