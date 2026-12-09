import Foundation
import Observation

/// An in-memory cache of fetched data, keyed by id.
///
/// Screens read `value(for:)` and call `ensureFresh(_:)` when they appear: cached data shows right away and is only
/// fetched again when it is missing, marked stale, or older than `maxAge`. Requests for the same key share one fetch.
/// `invalidate(_:)` marks an entry stale and changes its `token(for:)`, so a screen that keys its `.task(id:)` on the
/// token refreshes while it is on screen; entries nobody shows are refreshed the next time they are needed.
///
/// While offline (`isReachable` returns false) nothing is fetched: cached values are served as they are, and a key
/// with nothing cached fails with `APIError.noInternet`. `onChange` reports every write, so a persistence layer can
/// keep a copy on disk; `restore(_:for:fetchedAt:)` brings such a copy back as a stale entry.
@Observable
@MainActor
final class DataCache<Key: Hashable & Sendable, Value: Sendable> {
    struct Entry {
        var value: Value?
        var fetchedAt: Date?
        var isStale = false
        var isLoading = false
        /// Changes every time the entry is invalidated.
        var token = 0
    }

    private(set) var entries: [Key: Entry] = [:]

    @ObservationIgnored let maxAge: TimeInterval
    @ObservationIgnored private let fetch: @MainActor (Key) async throws -> Value
    /// Combines cached and fetched data, so a newer version already in the cache is not replaced by an older one.
    @ObservationIgnored private let merge: (_ cached: Value, _ incoming: Value) -> Value
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private var inFlight: [Key: Task<Value, any Error>] = [:]
    /// Bumped by `clear()`, so a fetch that started before it can't write into the emptied cache.
    @ObservationIgnored private var generation = 0
    /// Whether the server can be reached; when it can't, cached values are served without fetching.
    @ObservationIgnored var isReachable: () -> Bool = { true }
    /// Called after a value is written (nil when it was removed), for example to save it to disk.
    @ObservationIgnored var onChange: ((Key, Value?) -> Void)?

    init(maxAge: TimeInterval = 60, now: @escaping () -> Date = Date.init,
         merge: @escaping (_ cached: Value, _ incoming: Value) -> Value = { _, incoming in incoming },
         fetch: @escaping @MainActor (Key) async throws -> Value) {
        self.maxAge = maxAge
        self.now = now
        self.merge = merge
        self.fetch = fetch
    }

    func value(for key: Key) -> Value? { entries[key]?.value }
    func isLoading(_ key: Key) -> Bool { entries[key]?.isLoading ?? false }
    func token(for key: Key) -> Int { entries[key]?.token ?? 0 }

    func needsRefresh(_ key: Key) -> Bool {
        guard let entry = entries[key], entry.value != nil, let fetchedAt = entry.fetchedAt else { return true }
        return entry.isStale || now().timeIntervalSince(fetchedAt) > maxAge
    }

    /// Returns the cached value when it is still fresh, otherwise fetches it.
    @discardableResult
    func ensureFresh(_ key: Key) async throws -> Value {
        if !needsRefresh(key), let value = entries[key]?.value { return value }
        return try await refresh(key)
    }

    /// Fetches the value now, joining a fetch that is already running for the same key.
    @discardableResult
    func refresh(_ key: Key) async throws -> Value {
        if let running = inFlight[key] { return try await running.value }
        guard isReachable() else {
            if let value = entries[key]?.value { return value }
            throw APIError.noInternet
        }
        let generation = generation
        let startToken = token(for: key)
        let task = Task { try await fetch(key) }
        inFlight[key] = task
        entries[key, default: Entry()].isLoading = true
        let result = await task.result
        guard self.generation == generation else { throw CancellationError() }
        inFlight[key] = nil
        entries[key]?.isLoading = false
        let value = try result.get()
        // Invalidated while the request was running: the answer may already be out of date, so ask again.
        if token(for: key) != startToken { return try await refresh(key) }
        return store(value, for: key)
    }

    /// Writes a value the app already has, such as the response of a change it made.
    @discardableResult
    func put(_ value: Value, for key: Key) -> Value { store(value, for: key) }

    /// Changes a cached value in place. Does nothing when the key isn't cached.
    func update(_ key: Key, _ change: (inout Value) -> Void) {
        guard var value = entries[key]?.value else { return }
        change(&value)
        entries[key]?.value = value
        onChange?(key, value)
    }

    /// Changes every cached value, for example to drop a deleted item from all lists.
    func updateAll(_ change: (inout Value) -> Void) {
        for key in entries.keys { update(key, change) }
    }

    func remove(_ key: Key) {
        inFlight[key]?.cancel()
        inFlight[key] = nil
        entries[key] = nil
        onChange?(key, nil)
    }

    /// Brings back a value saved earlier, such as a copy from disk at launch. It counts as stale, so it is shown
    /// right away and fetched again as soon as the server can be reached. A value already in memory is kept.
    func restore(_ value: Value, for key: Key, fetchedAt: Date) {
        guard entries[key]?.value == nil else { return }
        var entry = entries[key] ?? Entry()
        entry.value = value
        entry.fetchedAt = fetchedAt
        entry.isStale = true
        entries[key] = entry
    }

    /// Marks the entry stale. Screens showing it refresh through its token.
    func invalidate(_ key: Key) {
        entries[key, default: Entry()].isStale = true
        entries[key]?.token += 1
    }

    func invalidateAll() {
        for key in entries.keys { invalidate(key) }
    }

    /// Forgets everything, for example when the user signs out.
    func clear() {
        generation += 1
        inFlight.values.forEach { $0.cancel() }
        inFlight = [:]
        entries = [:]
    }

    private func store(_ value: Value, for key: Key) -> Value {
        let merged = entries[key]?.value.map { merge($0, value) } ?? value
        var entry = entries[key] ?? Entry()
        entry.value = merged
        entry.fetchedAt = now()
        entry.isStale = false
        entries[key] = entry
        onChange?(key, merged)
        return merged
    }
}
