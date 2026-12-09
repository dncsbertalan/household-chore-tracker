import XCTest
@testable import Tracker

/// What works offline, how offline changes show up and wait, and what survives a restart.
@MainActor
final class OfflineModeTests: XCTestCase {
    private var connectivity: Connectivity!
    private var store: DataStore!
    private var sync: OfflineSync!
    private var actions: OfflineChoreActions!
    private var database: LocalDatabase!
    private let userId = UUID()

    override func setUp() async throws {
        connectivity = Connectivity(isOnline: false)
        store = makeStore()
        sync = OfflineSync(store: store, sender: ChoreMutationSender(repository: PreviewChoreRepository()))
        actions = OfflineChoreActions(store: store, sync: sync, now: { Date(timeIntervalSince1970: 1_000) })
        database = try LocalDatabase.inMemory()
        await sync.start(userId: userId, database: database)
    }

    private func makeStore() -> DataStore {
        DataStore(households: PreviewHouseholdRepository(), chores: PreviewChoreRepository(),
                  invitations: PreviewHouseholdInvitationRepository(), roles: PreviewHouseholdRoleRepository(),
                  connectivity: connectivity)
    }

    private func listedChore() -> ChoreResponse? {
        store.householdChores.value(for: SyncFixtures.householdId)?.first
    }

    // MARK: Gating

    func testOnlyDayToDayChoreActionsWorkOffline() {
        let state = AppState()
        state.isOnline = false
        XCTAssertTrue(state.allows(.viewChores))
        XCTAssertTrue(state.allows(.completeChore))
        XCTAssertTrue(state.allows(.startChore))
        XCTAssertTrue(state.allows(.createChore))
        XCTAssertFalse(state.allows(.requiresConnection))

        state.isOnline = true
        XCTAssertTrue(state.allows(.requiresConnection))
    }

    func testReviewsNeedTheConnectionButCompletingDoesNot() {
        XCTAssertTrue(ChoreDetailAction.start.worksOffline)
        XCTAssertTrue(ChoreDetailAction.complete(UUID(), again: false).worksOffline)
        XCTAssertFalse(ChoreDetailAction.approve(UUID()).worksOffline)
        XCTAssertFalse(ChoreDetailAction.reject(UUID()).worksOffline)
    }

    // MARK: Offline changes

    func testCompletingOfflineShowsRightAwayAndWaitsInTheOutbox() async {
        let chore = SyncFixtures.chore(occurrenceId: UUID())
        store.householdChores.put([chore], for: SyncFixtures.householdId)

        await actions.complete(chore)

        XCTAssertEqual(listedChore()?.occurrence?.occurrenceStatus, .completed)
        XCTAssertEqual(listedChore()?.version, chore.version, "the server's copy replaces this one when it arrives")
        XCTAssertTrue(sync.isPending(chore.id))
        guard case .complete(_, let occurrenceId, let request)? = sync.pending.first?.mutation else {
            return XCTFail("the completion was not queued")
        }
        XCTAssertEqual(occurrenceId, chore.occurrence?.id)
        XCTAssertEqual(request.completedAt, Date(timeIntervalSince1970: 1_000), "the real completion time is kept")
    }

    func testCompletingAChoreStartedOfflineWaitsForTheServersOccurrence() async {
        let chore = SyncFixtures.chore(canStart: true)
        store.householdChores.put([chore], for: SyncFixtures.householdId)

        await actions.start(chore)
        let started = try! XCTUnwrap(listedChore())
        XCTAssertEqual(started.occurrence?.occurrenceStatus, .pending)
        await actions.complete(started)

        XCTAssertEqual(sync.pending.map(\.mutation.kind), [.start, .complete])
        guard case .complete(_, let occurrenceId, _)? = sync.pending.last?.mutation else { return XCTFail() }
        XCTAssertNil(occurrenceId, "the placeholder id is never sent")
    }

    func testDetailScreenSavesCompletionsOfflineButNotReviews() async {
        let chore = SyncFixtures.chore(occurrenceId: UUID())
        store.householdChores.put([chore], for: SyncFixtures.householdId)
        let viewModel = ChoreDetailViewModel(choreId: chore.id, store: store, repository: PreviewChoreRepository(),
                                             offline: actions)

        await viewModel.perform(.approve(UUID()))
        XCTAssertTrue(sync.pending.isEmpty, "approvals are online only")

        await viewModel.perform(.complete(try! XCTUnwrap(chore.occurrence?.id)))
        XCTAssertEqual(sync.pending.map(\.mutation.kind), [.complete])
    }

    func testANewChoreCreatedOfflineIsListedAndQueued() async {
        let household = HouseholdResponse.mockData
        store.householdChores.put([], for: household.id)
        let viewModel = CreateChoreViewModel(household: household, repository: PreviewChoreRepository(), offline: actions)
        viewModel.title = "Vacuum the hallway"

        await viewModel.create()

        XCTAssertTrue(viewModel.savedOffline)
        XCTAssertEqual(store.householdChores.value(for: household.id)?.map(\.title), ["Vacuum the hallway"])
        XCTAssertEqual(sync.pending.map(\.mutation.kind), [.create])
    }

    func testEditingAChoreOfflineIsNotSaved() async {
        let chore = SyncFixtures.chore(occurrenceId: UUID())
        let viewModel = CreateChoreViewModel(household: .mockData, repository: PreviewChoreRepository(), editing: chore,
                                             offline: actions)
        XCTAssertFalse(viewModel.worksOffline)

        await viewModel.create()

        XCTAssertFalse(viewModel.creationSucceeded)
        XCTAssertTrue(sync.pending.isEmpty)
    }

    // MARK: Saved data

    func testSavedDataAndWaitingChangesSurviveARestart() async {
        let chore = SyncFixtures.chore(occurrenceId: UUID())
        store.householdChores.put([chore], for: SyncFixtures.householdId)
        await actions.complete(chore)
        sync.stop()

        // A fresh store and sync on the same database, as after the app was closed while offline.
        let restartedStore = makeStore()
        let restarted = OfflineSync(store: restartedStore, sender: ChoreMutationSender(repository: PreviewChoreRepository()))
        await restarted.start(userId: userId, database: database)

        let restored = restartedStore.householdChores.value(for: SyncFixtures.householdId)
        XCTAssertEqual(restored?.map(\.id), [chore.id])
        XCTAssertEqual(restored?.first?.occurrence?.occurrenceStatus, .completed, "the optimistic copy is what was saved")
        XCTAssertTrue(restartedStore.householdChores.needsRefresh(SyncFixtures.householdId), "saved data refreshes when online")
        XCTAssertEqual(restarted.pending.map(\.mutation.kind), [.complete])
    }

    func testOfflineCachesServeSavedDataWithoutFetching() async throws {
        let chore = SyncFixtures.chore()
        store.householdChores.put([chore], for: SyncFixtures.householdId)
        store.householdChores.invalidate(SyncFixtures.householdId)

        let served = try await store.householdChores.ensureFresh(SyncFixtures.householdId)
        XCTAssertEqual(served.map(\.id), [chore.id])

        do {
            _ = try await store.householdChores.ensureFresh(UUID())
            XCTFail("nothing is cached for this household")
        } catch APIError.noInternet {
        }
    }

    func testDroppedChangesLeaveANoticeAndUndoTheOptimisticCopy() async {
        let chore = SyncFixtures.chore(occurrenceId: UUID())
        store.householdChores.put([chore], for: SyncFixtures.householdId)
        await actions.complete(chore)
        let entry = try! XCTUnwrap(sync.pending.first)

        sync.syncEngine(dropped: entry, reason: .notAllowed)

        XCTAssertEqual(sync.notices.map(\.reason), [.notAllowed])
        XCTAssertTrue(store.householdChores.needsRefresh(SyncFixtures.householdId), "the server's copy is fetched again")
        sync.dismiss(try! XCTUnwrap(sync.notices.first))
        XCTAssertTrue(sync.notices.isEmpty)
    }
}
