import Foundation
import Observation

@Observable
@MainActor
final class ChoreDetailViewModel {
    private(set) var chore: ChoreResponse?
    private(set) var isLoading = false
    private(set) var isStarting = false
    var errorMessage: String?
    private(set) var household: HouseholdResponse?
    private(set) var isActing = false
    private(set) var recent: [ChoreHistoryEntryResponse] = []
    private(set) var total = 0
    private(set) var actionPath: String?
    private(set) var notice: String?
    private(set) var mutationCount = 0
    private var loadedRevision: Int?
    private var loadToken = UUID()
    private var needsRefresh = false

    func clearNotice() { notice = nil }
    func history(page: Int) async throws -> [ChoreHistoryEntryResponse] { try await repository.history(choreId: choreId, page: page) }

    var isBusy: Bool { isStarting || isActing || isLoading }
    
    @ObservationIgnored
    private let householdRepository: any HouseholdRepositoryProtocol
    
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

    init(choreId: UUID, repository: any ChoreRepositoryProtocol, householdRepository: any HouseholdRepositoryProtocol) {
        self.householdRepository = householdRepository
        self.choreId = choreId
        self.repository = repository
    }

    func load(revision: Int? = nil) async {
        if let revision, revision == loadedRevision { return }
        guard !isStarting && !isActing else { needsRefresh = true; return }
        let token = UUID()
        loadToken = token
        isLoading = true
        errorMessage = nil
        defer { if token == loadToken { isLoading = false } }
        do {
            let response = try await repository.summary(choreId: choreId)
            try Task.checkCancellation()
            guard token == loadToken else { return }
            chore = response.chore
            recent = response.recent
            total = response.total
            let members = try await householdRepository.get(householdId: response.chore.householdId)
            guard !Task.isCancelled, token == loadToken else { return }
            household = members
            loadedRevision = revision
        } catch {
            guard !Task.isCancelled, token == loadToken else { return }
            if case APIError.notFound = error { chore = nil; household = nil }
            if case APIError.forbidden = error { chore = nil; household = nil }
            errorMessage = error.localizedDescription
        }
    }

    private func finishMutation() {
        isStarting = false
        isActing = false
        actionPath = nil
        if needsRefresh {
            needsRefresh = false
            Task { await load() }
        }
    }

    func startOccurrence() async {
        guard let chore, chore.isOnDemand, chore.actions?.canCreateOccurrence == true, !isBusy else { return }
        isStarting = true
        errorMessage = nil
        defer { finishMutation() }
        if startVersion != chore.version { startVersion = chore.version; startKey = UUID() }
        do {
            self.chore = try await repository.startOccurrence(choreId: choreId, version: chore.version, idempotencyKey: startKey)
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
        let request = ChoreActionRequest(version: chore.version, occurrenceVersion: chore.occurrence?.version,
                                         completionVersion: chore.pendingCompletion?.version)
        isActing = true
        errorMessage = nil
        defer { finishMutation() }
        do {
            actionPath = action.path
            let key = try mutationKey(path: action.path, request: request)
            self.chore = try await repository.perform(choreId: choreId, action: action, request: request, idempotencyKey: key)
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
            self.chore = try await repository.update(choreId: choreId, request: request, idempotencyKey: key)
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
