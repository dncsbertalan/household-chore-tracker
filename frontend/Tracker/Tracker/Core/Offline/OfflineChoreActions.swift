import Foundation

/// The chore changes that work offline: completing, starting and creating chores.
///
/// Each one shows up in the store right away (see `OptimisticChoreUpdates`) and waits in the outbox until
/// `OfflineSync` sends it. Online, view models call the API directly instead.
@MainActor
final class OfflineChoreActions {
    private let store: DataStore
    private let sync: OfflineSync
    private let now: () -> Date

    init(store: DataStore, sync: OfflineSync, now: @escaping () -> Date = Date.init) {
        self.store = store
        self.sync = sync
        self.now = now
    }

    /// Whether changes should go through the outbox, because the server can't be reached.
    var isOffline: Bool { !store.connectivity.isOnline }

    /// The quick action from a chore list: starts an on-demand chore or completes the current occurrence.
    func act(on chore: ChoreResponse) async {
        if chore.actions?.canCreateOccurrence == true {
            await start(chore)
        } else if chore.actions?.canComplete == true {
            await complete(chore)
        }
    }

    /// Completes the chore's current occurrence as the user, keeping the time it really happened.
    func complete(_ chore: ChoreResponse) async {
        guard let occurrence = chore.occurrence else { return }

        let completedAt = now()
        // An occurrence started offline has a placeholder id; the engine looks up the real one before sending.
        let startedOffline = sync.pending.contains {
            if case .start(let choreId, _) = $0.mutation { return choreId == chore.id }
            return false
        }
        let request = ChoreActionRequest(version: chore.version, occurrenceVersion: occurrence.version,
                                         completionVersion: nil, completedAt: completedAt)
        let mutation = OutboxMutation.complete(choreId: chore.id, occurrenceId: startedOffline ? nil : occurrence.id,
                                               request: request)

        let memberId = store.households.value(for: chore.householdId)?.me.id
        await record(mutation, chore: chore, optimistic: OptimisticChoreUpdates.completed(chore, by: memberId, at: completedAt))
    }

    /// Starts an on-demand chore.
    func start(_ chore: ChoreResponse) async {
        let mutation = OutboxMutation.start(choreId: chore.id, version: chore.version)
        await record(mutation, chore: chore, optimistic: OptimisticChoreUpdates.started(chore, at: now()))
    }

    /// Creates a chore from the form. The request already carries the chore's own id.
    func create(_ request: CreateChoreRequest, in household: HouseholdResponse) async {
        let chore = OptimisticChoreUpdates.created(from: request, in: household, at: now())
        store.insert(chore)
        await sync.enqueue(OutboxEntry(mutation: .create(request), householdId: household.id, baseVersion: 0))
    }

    private func record(_ mutation: OutboxMutation, chore: ChoreResponse, optimistic: ChoreResponse) async {
        store.insert(optimistic)
        store.choreSummaries.update(chore.id) { summary in
            summary = ChoreSummaryResponse(chore: optimistic, recent: summary.recent, total: summary.total)
        }
        await sync.enqueue(OutboxEntry(mutation: mutation, householdId: chore.householdId, baseVersion: chore.version))
    }
}
