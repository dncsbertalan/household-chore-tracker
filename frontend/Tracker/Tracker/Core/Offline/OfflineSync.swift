import Foundation
import Observation
import OSLog

/// Offline support for the signed-in user: opens their on-device database, keeps the store's copy of households and
/// chores on disk, and replays the outbox of offline changes through `SyncEngine` when the server can be reached.
///
/// Screens read `pendingCount`, `isPending(_:)` and `notices`; the app calls `start(userId:)` and `stop()` as
/// sessions begin and end, and `syncNow()` when the connection comes back.
@Observable
@MainActor
final class OfflineSync {
    /// Offline changes not yet on the server, oldest first.
    private(set) var pending: [OutboxEntry] = []
    /// Changes the server refused, waiting for the user to read and dismiss them.
    private(set) var notices: [SyncNotice] = []
    /// The session expired while changes were waiting; they are sent after the user signs in again.
    private(set) var needsSignIn = false

    var pendingCount: Int { pending.count }
    func isPending(_ choreId: UUID) -> Bool { pending.contains { $0.mutation.choreId == choreId } }

    @ObservationIgnored private let store: DataStore
    @ObservationIgnored private let sender: any ChoreMutationSending
    @ObservationIgnored private var session: Session?
    /// The app session the open data belongs to, so signing in again reloads it into the emptied store.
    @ObservationIgnored var openedRevision: Int?
    @ObservationIgnored private static let log = Logger(subsystem: "hu.dncs.Tracker", category: "OfflineSync")

    /// What belongs to one signed-in user.
    private struct Session {
        let userId: UUID
        let database: LocalDatabase
        let persistence: DataStorePersistence
        let snapshots: SwiftDataSnapshotStore
        let outbox: any OutboxStore
        let engine: SyncEngine
    }

    init(store: DataStore, sender: any ChoreMutationSending) {
        self.store = store
        self.sender = sender
    }

    /// The user whose data is open, if any.
    var userId: UUID? { session?.userId }

    // MARK: Session

    /// Opens the user's saved data and sends anything left from an earlier run.
    func start(userId: UUID) async {
        guard session?.userId != userId else { return }

        do {
            await start(userId: userId, database: try LocalDatabase.open(userId: userId))
        } catch {
            Self.log.error("Offline data couldn't be opened: \(error.localizedDescription)")
        }
    }

    /// Opens the given database for the user; tests pass an in-memory one.
    func start(userId: UUID, database: LocalDatabase) async {
        stop()

        let snapshots = SwiftDataSnapshotStore(database: database)
        let persistence = DataStorePersistence(snapshots: snapshots)
        let outbox = SwiftDataOutboxStore(database: database)
        let connectivity = store.connectivity
        let engine = SyncEngine(outbox: outbox, sender: sender) { await connectivity.isOnline }

        persistence.attach(to: store)
        session = Session(userId: userId, database: database, persistence: persistence, snapshots: snapshots,
                          outbox: outbox, engine: engine)
        await engine.setDelegate(self)
        pending = await outbox.entries()
        await syncNow()
    }

    /// Closes the user's data; it stays on the device for their next sign-in.
    func stop() {
        guard let session else { return }
        session.persistence.detach(from: store)
        self.session = nil
        openedRevision = nil
        pending = []
        notices = []
        needsSignIn = false
    }

    /// Signs out for good: forgets unsent changes and deletes the user's data from the device.
    func discardAndClose() async {
        guard let session else { return }
        await session.outbox.removeAll()
        let userId = session.userId
        stop()
        LocalDatabase.delete(userId: userId)
    }

    /// Sends waiting changes now, if the server can be reached.
    func syncNow() async {
        guard let session, store.connectivity.isOnline else { return }
        needsSignIn = false
        await session.engine.run()
    }

    // MARK: Changes made offline

    /// Puts a change in the outbox; `OfflineChoreActions` has already shown it in the store.
    func enqueue(_ entry: OutboxEntry) async {
        guard let session else { return }
        await session.outbox.add(entry)
        pending = await session.outbox.entries()
    }

    func dismiss(_ notice: SyncNotice) {
        notices.removeAll { $0.id == notice.id }
    }

    // MARK: Current user

    /// Saves the signed-in user's profile, so names and permissions work after an offline launch.
    func remember(_ user: CurrentUserResponse) {
        session?.snapshots.saveCurrentUser(user)
    }

    /// The profile saved for the open user, if any.
    func rememberedUser() -> CurrentUserResponse? {
        session?.snapshots.currentUser()
    }
}

// MARK: - SyncEngineDelegate

extension OfflineSync: SyncEngineDelegate {
    func syncEngine(applied entry: OutboxEntry, result chore: ChoreResponse) {
        // The server's copy replaces the optimistic one; the detail screen reloads for its recent history.
        store.insert(chore)
        store.choreSummaries.invalidate(chore.id)
    }

    func syncEngine(dropped entry: OutboxEntry, reason: SyncDropReason) {
        let choreId = entry.mutation.choreId
        let title = choreTitle(choreId) ?? String(localized: "A chore")
        notices.append(SyncNotice(choreTitle: title, reason: reason,
                                  otherMemberName: memberName(for: reason, householdId: entry.householdId)))

        // Undo the optimistic copy: the server's state wins.
        switch (entry.mutation, reason) {
        case (.create, _), (_, .removed):
            store.removeChore(choreId)
        default:
            store.choresChanged(choreId)
        }
    }

    func syncEngine(pendingChanged entries: [OutboxEntry]) {
        pending = entries
    }

    func syncEngineNeedsSignIn() {
        needsSignIn = true
    }

    func syncEngineFinished() {
        // Everything is on the server: bring every screen back to the server's state.
        store.householdsChanged()
    }

    private func choreTitle(_ id: UUID) -> String? {
        if let chore = store.choreOverview.value(for: .all)?.first(where: { $0.id == id }) { return chore.title }
        return store.householdChores.entries.values.lazy.compactMap { [id] in $0.value?.first { $0.id == id }?.title }.first
    }

    private func memberName(for reason: SyncDropReason, householdId: UUID) -> String? {
        guard case .completedByOther(let memberId?) = reason,
              let member = store.households.value(for: householdId)?.members.first(where: { $0.id == memberId })
        else { return nil }
        return member.nickname ?? member.firstName
    }
}
