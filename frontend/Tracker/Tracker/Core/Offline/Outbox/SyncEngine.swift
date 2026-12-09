import Foundation

/// Hears what happened to offline changes while the outbox is replayed.
@MainActor
protocol SyncEngineDelegate: AnyObject {
    /// The server applied the change; `chore` is its state afterwards.
    func syncEngine(applied entry: OutboxEntry, result chore: ChoreResponse)
    /// The change was given up; the optimistic copy has to be rolled back.
    func syncEngine(dropped entry: OutboxEntry, reason: SyncDropReason)
    /// The outbox changed: an entry was sent, dropped or rebuilt.
    func syncEngine(pendingChanged entries: [OutboxEntry])
    /// Replay stopped because the session expired; it resumes after the user signs in again.
    func syncEngineNeedsSignIn()
    /// The outbox is empty and everything was sent.
    func syncEngineFinished()
}

/// Sends offline changes to the server, oldest first and one at a time, so a later change never overtakes the one
/// it depends on (for example completing a chore that was started offline).
///
/// Each entry keeps its idempotency key across attempts and app restarts: if the server applied a change but the
/// answer was lost, sending it again returns the first result instead of applying it twice. Network failures pause
/// the replay until `run()` is called again; conflicts are settled by `SyncConflictPolicy`.
actor SyncEngine {
    /// Conflicts on one entry before it is given up, so a chore that keeps changing can't hold up the queue.
    static let maxConflictRetries = 3

    private let outbox: any OutboxStore
    private let sender: any ChoreMutationSending
    private let isOnline: @Sendable () async -> Bool
    private weak var delegate: (any SyncEngineDelegate)?
    private var isRunning = false
    private var runAgain = false
    /// Conflicts seen per entry during this app run.
    private var conflicts: [UUID: Int] = [:]

    init(outbox: any OutboxStore, sender: any ChoreMutationSending, isOnline: @escaping @Sendable () async -> Bool) {
        self.outbox = outbox
        self.sender = sender
        self.isOnline = isOnline
    }

    func setDelegate(_ delegate: any SyncEngineDelegate) {
        self.delegate = delegate
    }

    /// Replays the outbox. A call while a replay is running makes it go over the outbox once more when it ends.
    func run() async {
        guard !isRunning else {
            runAgain = true
            return
        }

        isRunning = true
        defer { isRunning = false }

        repeat {
            runAgain = false
            await drain()
        } while runAgain
    }

    private enum Outcome {
        case next
        case pause
    }

    private func drain() async {
        while await isOnline(), let entry = await outbox.entries().first {
            let outcome = await attempt(entry)
            await notifyPending()

            if case .pause = outcome { return }
        }

        guard await outbox.entries().isEmpty else { return }
        await delegate?.syncEngineFinished()
    }

    private func attempt(_ entry: OutboxEntry) async -> Outcome {
        do {
            // A completion of an occurrence started offline needs the id the server gave that occurrence.
            if case .complete(let choreId, nil, _) = entry.mutation {
                return await settleConflict(entry, latest: try await sender.latest(choreId: choreId), countsAsRetry: false)
            }

            let chore = try await sender.send(entry.mutation, idempotencyKey: entry.idempotencyKey)
            conflicts[entry.id] = nil
            await outbox.remove(entry.id)
            await delegate?.syncEngine(applied: entry, result: chore)
            return .next
        } catch {
            return await handle(error, for: entry)
        }
    }

    private func handle(_ error: any Error, for entry: OutboxEntry) async -> Outcome {
        switch error {
        case APIError.conflict:
            do {
                return await settleConflict(entry, latest: try await sender.latest(choreId: entry.mutation.choreId),
                                            countsAsRetry: true)
            } catch {
                return await handle(error, for: entry)
            }

        case APIError.notFound:
            return await drop(entry, reason: .removed)

        case APIError.forbidden:
            return await drop(entry, reason: .notAllowed)

        case APIError.clientError(_, let message):
            return await drop(entry, reason: .rejected(message))

        case APIError.unauthorized:
            await recordFailure(of: entry, error)
            await delegate?.syncEngineNeedsSignIn()
            return .pause

        default:
            // Offline, timed out, rate limited or a server error: try again on the next run.
            await recordFailure(of: entry, error)
            return .pause
        }
    }

    private func settleConflict(_ entry: OutboxEntry, latest chore: ChoreResponse, countsAsRetry: Bool) async -> Outcome {
        if countsAsRetry {
            conflicts[entry.id, default: 0] += 1
            if conflicts[entry.id, default: 0] > Self.maxConflictRetries {
                return await drop(entry, reason: .choreChanged)
            }
        }

        switch SyncConflictPolicy.resolve(entry.mutation, latest: chore) {
        case .retry(let mutation, let baseVersion):
            await outbox.update(entry.retried(as: mutation, baseVersion: baseVersion))
            return .next

        case .drop(let reason):
            return await drop(entry, reason: reason)
        }
    }

    private func drop(_ entry: OutboxEntry, reason: SyncDropReason) async -> Outcome {
        conflicts[entry.id] = nil
        await outbox.remove(entry.id)
        await delegate?.syncEngine(dropped: entry, reason: reason)
        return .next
    }

    private func recordFailure(of entry: OutboxEntry, _ error: any Error) async {
        var failed = entry
        failed.attempts += 1
        failed.lastError = error.localizedDescription
        await outbox.update(failed)
    }

    private func notifyPending() async {
        let entries = await outbox.entries()
        await delegate?.syncEngine(pendingChanged: entries)
    }
}
