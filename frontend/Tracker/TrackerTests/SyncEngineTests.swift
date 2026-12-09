import XCTest
@testable import Tracker

/// Replaying the outbox: order, idempotency keys, conflicts and restarts.
@MainActor
final class SyncEngineTests: XCTestCase {
    /// Answers sends from a script and records what was sent.
    private actor FakeSender: ChoreMutationSending {
        enum Answer {
            case success(ChoreResponse)
            case failure(any Error)
        }

        private(set) var sent: [(mutation: OutboxMutation, key: UUID)] = []
        private var answers: [Answer]
        private let latestChore: ChoreResponse?

        init(_ answers: [Answer], latest: ChoreResponse? = nil) {
            self.answers = answers
            self.latestChore = latest
        }

        func send(_ mutation: OutboxMutation, idempotencyKey: UUID) async throws -> ChoreResponse {
            sent.append((mutation, idempotencyKey))
            switch answers.isEmpty ? .failure(URLError(.notConnectedToInternet)) : answers.removeFirst() {
            case .success(let chore): return chore
            case .failure(let error): throw error
            }
        }

        func latest(choreId: UUID) async throws -> ChoreResponse {
            guard let latestChore else { throw APIError.notFound }
            return latestChore
        }
    }

    @MainActor private final class Recorder: SyncEngineDelegate {
        var applied: [UUID] = []
        var dropped: [(UUID, SyncDropReason)] = []
        var needsSignIn = false
        var finished = 0

        func syncEngine(applied entry: OutboxEntry, result chore: ChoreResponse) { applied.append(entry.id) }
        func syncEngine(dropped entry: OutboxEntry, reason: SyncDropReason) { dropped.append((entry.id, reason)) }
        func syncEngine(pendingChanged entries: [OutboxEntry]) {}
        func syncEngineNeedsSignIn() { needsSignIn = true }
        func syncEngineFinished() { finished += 1 }
    }

    private func engine(_ outbox: InMemoryOutboxStore, _ sender: FakeSender, recorder: Recorder) async -> SyncEngine {
        let engine = SyncEngine(outbox: outbox, sender: sender) { true }
        await engine.setDelegate(recorder)
        return engine
    }

    private func entry(_ mutation: OutboxMutation, at seconds: TimeInterval) -> OutboxEntry {
        OutboxEntry(mutation: mutation, householdId: SyncFixtures.householdId, baseVersion: 1,
                    createdAt: Date(timeIntervalSince1970: seconds))
    }

    // MARK: Order and keys

    func testChangesAreSentOldestFirstAndRemovedOnceApplied() async {
        let later = entry(.start(choreId: UUID(), version: 1), at: 20)
        let earlier = entry(.start(choreId: UUID(), version: 1), at: 10)
        let outbox = InMemoryOutboxStore([later, earlier])
        let sender = FakeSender([.success(SyncFixtures.chore()), .success(SyncFixtures.chore())])
        let recorder = Recorder()

        await engine(outbox, sender, recorder: recorder).run()

        let sent = await sender.sent
        XCTAssertEqual(sent.map(\.key), [earlier.idempotencyKey, later.idempotencyKey])
        XCTAssertEqual(recorder.applied, [earlier.id, later.id])
        XCTAssertEqual(recorder.finished, 1)
        let remaining = await outbox.entries()
        XCTAssertTrue(remaining.isEmpty)
    }

    func testANetworkFailurePausesAndTheRetryReusesTheKey() async {
        let change = entry(.start(choreId: UUID(), version: 1), at: 0)
        let outbox = InMemoryOutboxStore([change])
        let sender = FakeSender([.failure(URLError(.timedOut)), .success(SyncFixtures.chore())])
        let recorder = Recorder()
        let engine = await engine(outbox, sender, recorder: recorder)

        await engine.run()
        let waiting = await outbox.entries()
        XCTAssertEqual(waiting.map(\.id), [change.id], "a failed send stays in the outbox")
        XCTAssertEqual(waiting.first?.attempts, 1)
        XCTAssertEqual(recorder.finished, 0)

        await engine.run()
        let keys = await sender.sent.map(\.key)
        XCTAssertEqual(keys, [change.idempotencyKey, change.idempotencyKey], "the same key is sent again")
        XCTAssertEqual(recorder.applied, [change.id])
    }

    func testARestartedEngineContinuesWhereTheLastOneStopped() async {
        let first = entry(.start(choreId: UUID(), version: 1), at: 1)
        let second = entry(.start(choreId: UUID(), version: 1), at: 2)
        let outbox = InMemoryOutboxStore([first, second])

        // The first run sends one change, then loses the connection.
        let interrupted = FakeSender([.success(SyncFixtures.chore()), .failure(URLError(.networkConnectionLost))])
        await engine(outbox, interrupted, recorder: Recorder()).run()
        let left = await outbox.entries()
        XCTAssertEqual(left.map(\.id), [second.id])

        // A new engine, as after the app was closed and opened again, finishes the rest with the saved key.
        let resumed = FakeSender([.success(SyncFixtures.chore())])
        let recorder = Recorder()
        await engine(outbox, resumed, recorder: recorder).run()
        let keys = await resumed.sent.map(\.key)
        XCTAssertEqual(keys, [second.idempotencyKey])
        XCTAssertEqual(recorder.applied, [second.id])
    }

    func testAnExpiredSessionPausesUntilSignIn() async {
        let change = entry(.start(choreId: UUID(), version: 1), at: 0)
        let outbox = InMemoryOutboxStore([change])
        let recorder = Recorder()

        await engine(outbox, FakeSender([.failure(APIError.unauthorized)]), recorder: recorder).run()

        XCTAssertTrue(recorder.needsSignIn)
        let waiting = await outbox.entries()
        XCTAssertEqual(waiting.map(\.id), [change.id], "nothing is lost while signed out")
    }

    // MARK: Conflicts

    func testACompletionAgainstAnOldVersionIsSentAgainForTheSameOccurrence() async {
        let occurrence = UUID()
        let completedAt = Date(timeIntervalSince1970: 500)
        let request = ChoreActionRequest(version: 1, occurrenceVersion: 1, completionVersion: nil, completedAt: completedAt)
        let change = entry(.complete(choreId: SyncFixtures.choreId, occurrenceId: occurrence, request: request), at: 0)
        let latest = SyncFixtures.chore(version: 4, occurrenceId: occurrence, occurrenceVersion: 2)
        let outbox = InMemoryOutboxStore([change])
        let sender = FakeSender([.failure(APIError.conflict(nil)), .success(latest)], latest: latest)
        let recorder = Recorder()

        await engine(outbox, sender, recorder: recorder).run()

        let sent = await sender.sent
        XCTAssertEqual(sent.count, 2)
        XCTAssertEqual(sent[1].mutation, .complete(choreId: SyncFixtures.choreId, occurrenceId: occurrence, request:
            ChoreActionRequest(version: 4, occurrenceVersion: 2, completionVersion: nil, completedAt: completedAt)))
        XCTAssertNotEqual(sent[1].key, sent[0].key, "the refused attempt was never applied, so a new key is safe")
        XCTAssertEqual(recorder.applied, [change.id])
    }

    func testACompletionSomeoneElseAlreadyMadeIsDroppedNamingThem() async {
        let occurrence = UUID()
        let other = UUID()
        let request = ChoreActionRequest(version: 1, occurrenceVersion: 1, completionVersion: nil)
        let change = entry(.complete(choreId: SyncFixtures.choreId, occurrenceId: occurrence, request: request), at: 0)
        let latest = SyncFixtures.chore(version: 3, occurrenceId: occurrence, status: .completed, completedBy: other)
        let outbox = InMemoryOutboxStore([change])
        let recorder = Recorder()

        await engine(outbox, FakeSender([.failure(APIError.conflict(nil))], latest: latest), recorder: recorder).run()

        XCTAssertEqual(recorder.dropped.map(\.1), [.completedByOther(memberId: other)])
        let remaining = await outbox.entries()
        XCTAssertTrue(remaining.isEmpty)
    }

    func testLostAccessAndDeletedChoresAreDropped() async {
        let forbidden = entry(.start(choreId: UUID(), version: 1), at: 1)
        let missing = entry(.start(choreId: UUID(), version: 1), at: 2)
        let outbox = InMemoryOutboxStore([forbidden, missing])
        let recorder = Recorder()

        await engine(outbox, FakeSender([.failure(APIError.forbidden), .failure(APIError.notFound)]), recorder: recorder).run()

        XCTAssertEqual(recorder.dropped.map(\.0), [forbidden.id, missing.id])
        XCTAssertEqual(recorder.dropped.map(\.1), [.notAllowed, .removed])
    }

    func testACompletionOfAnOccurrenceStartedOfflineUsesTheServersOccurrence() async {
        let serverOccurrence = UUID()
        let request = ChoreActionRequest(version: 1, occurrenceVersion: 0, completionVersion: nil)
        let change = entry(.complete(choreId: SyncFixtures.choreId, occurrenceId: nil, request: request), at: 0)
        let latest = SyncFixtures.chore(version: 2, occurrenceId: serverOccurrence, occurrenceVersion: 0)
        let outbox = InMemoryOutboxStore([change])
        let sender = FakeSender([.success(latest)], latest: latest)

        await engine(outbox, sender, recorder: Recorder()).run()

        let sent = await sender.sent
        guard case .complete(_, let occurrenceId, let rebuilt)? = sent.first?.mutation else {
            return XCTFail("the completion was not sent")
        }
        XCTAssertEqual(occurrenceId, serverOccurrence)
        XCTAssertEqual(rebuilt.version, 2)
    }

    func testStartingAChoreSomeoneAlreadyStartedIsDropped() {
        let latest = SyncFixtures.chore(version: 2, occurrenceId: UUID(), canStart: false)
        XCTAssertEqual(SyncConflictPolicy.resolve(.start(choreId: latest.id, version: 1), latest: latest), .drop(.alreadyStarted))
    }
}

/// Chores for the sync tests.
enum SyncFixtures {
    static let householdId = UUID()
    static let choreId = UUID()

    static func chore(version: Int64 = 1, occurrenceId: UUID? = nil, occurrenceVersion: Int64 = 1,
                      status: ChoreResponse.Status = .pending, completedBy: UUID? = nil, canStart: Bool = false) -> ChoreResponse {
        let occurrence = occurrenceId.map {
            ChoreResponse.Occurrence(choreOccurrenceId: $0, scheduledAt: nil, dueAt: nil, occurrenceStatus: status,
                                     version: occurrenceVersion)
        }
        let completions = completedBy.flatMap { member in
            occurrenceId.map {
                [ChoreResponse.Completion(choreCompletionId: UUID(), choreOccurrenceId: $0, completedByHouseholdMemberId: member,
                                          status: "APPROVED", version: 0)]
            }
        }
        let isOpen = status == .pending || status == .inProgress
        return ChoreResponse(choreId: choreId, householdId: householdId, title: "Water the plants", description: nil,
                             completions: completions ?? [], version: version, occurrence: occurrence,
                             actions: .init(canCreateOccurrence: canStart, canComplete: occurrence != nil && isOpen))
    }
}
