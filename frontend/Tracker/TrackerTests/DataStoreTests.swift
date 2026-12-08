import XCTest
@testable import Tracker

@MainActor
final class DataStoreTests: XCTestCase {
    /// Counts fetches and can hold them open, so tests control when an answer arrives.
    private final class Source {
        var calls = 0
        var value = 1
        var gate: CheckedContinuation<Void, Never>?
        var holds = false

        func fetch() async -> Int {
            calls += 1
            if holds { await withCheckedContinuation { gate = $0 } }
            return value
        }

        func release() { gate?.resume(); gate = nil }
    }

    private var clock = Date(timeIntervalSince1970: 0)

    private func cache(_ source: Source) -> DataCache<String, Int> {
        DataCache(maxAge: 60, now: { [unowned self] in clock }) { _ in await source.fetch() }
    }

    func testCachedValueIsReusedUntilStaleOrTooOld() async throws {
        let source = Source()
        let cache = cache(source)
        XCTAssertNil(cache.value(for: "a"))
        let first = try await cache.ensureFresh("a")
        source.value = 2
        let second = try await cache.ensureFresh("a")
        XCTAssertEqual([first, second], [1, 1])
        XCTAssertEqual(source.calls, 1, "a fresh entry is served from the cache")

        clock.addTimeInterval(61)
        let aged = try await cache.ensureFresh("a")
        XCTAssertEqual(aged, 2)
        XCTAssertEqual(source.calls, 2, "an entry older than maxAge is fetched again")

        source.value = 3
        let token = cache.token(for: "a")
        cache.invalidate("a")
        XCTAssertNotEqual(cache.token(for: "a"), token, "screens showing the entry see the change")
        XCTAssertEqual(cache.value(for: "a"), 2, "a stale entry keeps showing its data while it refreshes")
        let refreshed = try await cache.ensureFresh("a")
        XCTAssertEqual(refreshed, 3)
        XCTAssertEqual(source.calls, 3)
    }

    func testConcurrentRequestsShareOneFetch() async throws {
        let source = Source()
        source.holds = true
        let cache = cache(source)
        async let first = cache.ensureFresh("a")
        async let second = cache.refresh("a")
        while source.gate == nil { await Task.yield() }
        XCTAssertTrue(cache.isLoading("a"))
        source.release()
        let values = try await [first, second]
        XCTAssertEqual(values, [1, 1])
        XCTAssertEqual(source.calls, 1)
        XCTAssertFalse(cache.isLoading("a"))
    }

    func testInvalidatingDuringAFetchAsksAgain() async throws {
        let source = Source()
        source.holds = true
        let cache = cache(source)
        let load = Task { try await cache.ensureFresh("a") }
        while source.gate == nil { await Task.yield() }
        source.value = 2
        cache.invalidate("a")
        source.holds = false
        source.release()
        let value = try await load.value
        XCTAssertEqual(value, 2, "the answer from before the change is not kept")
        XCTAssertEqual(source.calls, 2)
    }

    func testClearDropsDataAndLateAnswers() async throws {
        let source = Source()
        let cache = cache(source)
        try await cache.ensureFresh("a")
        source.holds = true
        let late = Task { try await cache.refresh("b") }
        while source.gate == nil { await Task.yield() }
        cache.clear()
        source.release()
        _ = try? await late.value
        XCTAssertNil(cache.value(for: "a"))
        XCTAssertNil(cache.value(for: "b"), "a fetch that started before sign-out can't refill the cache")
    }

    func testNewerChoreVersionWinsEverywhere() async throws {
        let store = DataStore.preview()
        let householdId = PreviewHouseholdRepository.mockedData[0].id
        let chores = try await store.householdChores.ensureFresh(householdId)
        var newer = try XCTUnwrap(chores.first)
        newer.version += 5

        store.apply(newer)
        XCTAssertEqual(store.householdChores.value(for: householdId)?.first { $0.id == newer.id }?.version, newer.version)

        var older = newer
        older.version -= 3
        store.apply(older)
        XCTAssertEqual(store.householdChores.value(for: householdId)?.first { $0.id == newer.id }?.version, newer.version,
                       "an older copy never replaces a newer one")

        store.removeChore(newer.id)
        XCTAssertFalse(store.householdChores.value(for: householdId)?.contains { $0.id == newer.id } ?? true)
    }

    func testEventsMarkTheRightEntriesStaleAndSignOutClears() async throws {
        let store = DataStore.preview()
        let householdId = PreviewHouseholdRepository.mockedData[0].id
        try await store.households.ensureFresh(householdId)
        try await store.householdChores.ensureFresh(householdId)
        try await store.invitationInbox.ensureFresh(.all)
        XCTAssertFalse(store.households.needsRefresh(householdId))

        store.choresChanged()
        XCTAssertTrue(store.householdChores.needsRefresh(householdId))
        XCTAssertFalse(store.households.needsRefresh(householdId), "a chore change leaves the household alone")
        XCTAssertFalse(store.invitationInbox.needsRefresh(.all))

        store.householdsChanged()
        XCTAssertTrue(store.households.needsRefresh(householdId))
        store.invitationsChanged()
        XCTAssertTrue(store.invitationInbox.needsRefresh(.all))

        store.clear()
        XCTAssertNil(store.households.value(for: householdId))
        XCTAssertNil(store.householdChores.value(for: householdId))
        XCTAssertNil(store.invitationInbox.value(for: .all))
    }
}
