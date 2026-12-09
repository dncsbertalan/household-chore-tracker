import Foundation
import Observation

@Observable
@MainActor
final class ChoreDetailViewModel {
    private(set) var isStarting = false
    var errorMessage: String?
    private(set) var isActing = false
    private(set) var actionPath: String?
    private(set) var notice: String?
    private(set) var mutationCount = 0
    private var needsRefresh = false

    func clearNotice() { notice = nil }
    func history(page: Int) async throws -> [ChoreHistoryEntryResponse] { try await repository.history(choreId: choreId, householdId: nil, page: page) }

    var isBusy: Bool { isStarting || isActing || isLoading }
    
    @ObservationIgnored private let store: DataStore
    
    @ObservationIgnored private var mutationKeys: [String: UUID] = [:]

    var canAssignMembers: Bool {
        guard let chore, let household else { return false }
        let permissions = household.me.householdRole.permissions
        let editable = chore.occurrence == nil || chore.occurrence?.occurrenceStatus == .pending || chore.occurrence?.occurrenceStatus == .inProgress
        return editable && permissions.contains(.choreUpdate) && permissions.contains(.choreAssignMember)
    }

    @ObservationIgnored let choreId: UUID
    @ObservationIgnored private let repository: any ChoreRepositoryProtocol
    @ObservationIgnored private var startVersion: Int64?
    @ObservationIgnored private var startKey = UUID()

    /// Completes and starts the chore while offline; nil where offline changes aren't supported, such as previews.
    @ObservationIgnored private let offline: OfflineChoreActions?

    init(choreId: UUID, store: DataStore, repository: any ChoreRepositoryProtocol, offline: OfflineChoreActions? = nil) {
        self.store = store
        self.choreId = choreId
        self.repository = repository
        self.offline = offline
    }

    private var summary: ChoreSummaryResponse? { store.choreSummaries.value(for: choreId) }
    /// The chore from its detail data, or until that loads, the copy a chore list already has, so the screen
    /// opens with its content instead of a spinner.
    var chore: ChoreResponse? { summary?.chore ?? listedChore }
    private var listedChore: ChoreResponse? {
        if let chore = store.choreOverview.value(for: .all)?.first(where: { $0.id == choreId }) { return chore }
        return store.householdChores.entries.values.lazy.compactMap { [choreId] in $0.value?.first { $0.id == choreId } }.first
    }
    var recent: [ChoreHistoryEntryResponse] { summary?.recent ?? [] }
    var total: Int { summary?.total ?? 0 }
    var household: HouseholdResponse? { chore.flatMap { store.households.value(for: $0.householdId) } }
    var isLoading: Bool { store.choreSummaries.isLoading(choreId) }
    /// Changes when the chore goes stale; the screen keys its refresh on it.
    var token: Int { store.choreSummaries.token(for: choreId) }

    /// Brings the chore and its household up to date, from the store when they are fresh.
    func load(force: Bool = false) async {
        guard !isStarting && !isActing else { needsRefresh = true; return }
        errorMessage = nil
        do {
            let summary = force ? try await store.choreSummaries.refresh(choreId) : try await store.choreSummaries.ensureFresh(choreId)
            try await store.households.ensureFresh(summary.chore.householdId)
        } catch is CancellationError {
        } catch {
            guard !Task.isCancelled else { return }
            switch error {
            case APIError.notFound, APIError.forbidden: store.choreSummaries.remove(choreId)
            default: break
            }
            errorMessage = error.localizedDescription
        }
    }

    private func finishMutation() {
        isStarting = false
        isActing = false
        actionPath = nil
        if needsRefresh {
            needsRefresh = false
            Task { await load(force: true) }
        }
    }

    func startOccurrence() async {
        guard let chore, chore.isOnDemand, chore.actions?.canCreateOccurrence == true, !isBusy else { return }
        isStarting = true
        errorMessage = nil
        defer { finishMutation() }
        if let offline, offline.isOffline {
            await offline.start(chore)
            notice = "Chore started"
            mutationCount += 1
            return
        }

        if startVersion != chore.version { startVersion = chore.version; startKey = UUID() }
        do {
            store.apply(try await repository.startOccurrence(choreId: choreId, version: chore.version, idempotencyKey: startKey))
            notice = "Chore started"
            mutationCount += 1
        } catch is CancellationError {
        } catch {
            guard !Task.isCancelled else { return }
            errorMessage = error.localizedDescription
        }
    }

    func perform(_ action: ChoreAction) async {
        guard let chore, !isBusy else { return }
        switch action {
        case .complete(let id):
            guard chore.actions?.canComplete == true, id == chore.occurrence?.id else { return }
        case .approve(let id):
            guard chore.actions?.canApprove == true, id == chore.pendingCompletion?.id else { return }
        case .reject(let id):
            guard chore.actions?.canReject == true, id == chore.pendingCompletion?.id else { return }
        }
        // Completing works offline through the outbox; reviews need the server.
        if let offline, offline.isOffline {
            guard case .complete = action else { return }
            isActing = true
            defer { finishMutation() }
            await offline.complete(chore)
            notice = "Saved. It will sync when you're back online."
            mutationCount += 1
            return
        }

        let request = ChoreActionRequest(version: chore.version, occurrenceVersion: chore.occurrence?.version,
                                         completionVersion: chore.pendingCompletion?.version)
        isActing = true
        errorMessage = nil
        defer { finishMutation() }
        do {
            actionPath = action.path
            let key = try mutationKey(path: action.path, request: request)
            store.apply(try await repository.perform(choreId: choreId, action: action, request: request, idempotencyKey: key))
            switch action {
            case .complete: notice = self.chore?.pendingCompletion == nil ? "Chore completed" : "Completion submitted"
            case .approve: notice = self.chore?.pendingCompletion == nil ? "Completion finalized" : "Approval recorded"
            case .reject: notice = "Changes requested"
            }
            mutationCount += 1
        } catch { errorMessage = error.localizedDescription }
    }

    func assignMembers(_ ids: Set<UUID>) async -> Bool {
        guard let chore, let household, canAssignMembers, !isBusy,
              ids.isSubset(of: Set(household.members.map(\.id))), ids != Set(chore.assignedMemberIds) else { return false }
        isActing = true
        errorMessage = nil
        defer { finishMutation() }
        do {
            let request = UpdateChoreRequest(chore: chore, assignedMemberIds: ids)
            let key = try mutationKey(path: "update", request: request)
            store.apply(try await repository.update(choreId: choreId, request: request, idempotencyKey: key))
            mutationCount += 1
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func delete() async -> Bool {
        guard let chore, !isBusy, household?.me.householdRole.permissions.contains(.choreDelete) == true else { return false }
        isActing = true
        defer { finishMutation() }
        do {
            try await repository.delete(choreId: chore.id, version: chore.version,
                idempotencyKey: mutationKey(path: "delete", request: chore.version))
            return true
        } catch { errorMessage = error.localizedDescription; return false }
    }

    private func mutationKey(path: String, request: some Encodable) throws -> UUID {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = .sortedKeys
        let signature = path + (try encoder.encode(request)).base64EncodedString()
        if let key = mutationKeys[signature] { return key }
        let key = UUID()
        mutationKeys[signature] = key
        return key
    }

}
