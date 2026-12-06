import Foundation
import Observation

@Observable
@MainActor
final class ChoreListViewModel {
    private(set) var chores: [ChoreResponse] = []
    private(set) var households: [HouseholdSummaryResponse] = []

    struct HouseholdGroup: Identifiable {
        let id: UUID
        let name: String?
        let chores: [ChoreResponse]
    }

    enum Filter: String, CaseIterable {
        case all = "All chores", mine = "Assigned to me", unassigned = "Unassigned", approvals = "Awaiting approval"
    }

    var filter = Filter.all
    private(set) var acting: Set<UUID> = []
    private(set) var successCount = 0
    @ObservationIgnored private var retryKeys: [UUID: (Int64, UUID)] = [:]

    func sections(now: Date, userId: UUID?) -> [(section: ChoreSection, items: [ChoreResponse])] {
        var buckets: [ChoreSection: [ChoreResponse]] = [:]
        let mine = Set(households.flatMap(\.members).filter { $0.userId == userId }.map(\.id))
        for chore in chores {
            guard let section = chore.section(at: now) else { continue }
            let ids = section == .idle ? chore.assignedMemberIds : chore.occurrence?.assignedMemberIds ?? chore.assignedMemberIds
            switch filter {
            case .mine where mine.isDisjoint(with: ids) && !chore.assignedMembers.contains(where: {
                $0.userId == userId && ids.contains($0.id)
            }): continue
            case .unassigned where !ids.isEmpty: continue
            case .approvals where section != .approval: continue
            default: break
            }
            buckets[section, default: []].append(chore)
        }
        return ChoreSection.allCases.compactMap { section in
            guard let items = buckets[section] else { return nil }
            return (section, items.sorted {
                let lhs = $0.occurrence?.dueAt ?? $0.occurrence?.scheduledAt ?? .distantFuture
                let rhs = $1.occurrence?.dueAt ?? $1.occurrence?.scheduledAt ?? .distantFuture
                if lhs != rhs { return lhs < rhs }
                let order = $0.title.localizedStandardCompare($1.title)
                return order == .orderedSame ? $0.id.uuidString < $1.id.uuidString : order == .orderedAscending
            })
        }
    }

    func act(on chore: ChoreResponse) async {
        guard acting.insert(chore.id).inserted else { return }
        defer { acting.remove(chore.id) }
        let key = retryKeys[chore.id].flatMap { $0.0 == chore.version ? $0.1 : nil } ?? UUID()
        retryKeys[chore.id] = (chore.version, key)
        do {
            let result: ChoreResponse
            if chore.actions?.canCreateOccurrence == true {
                result = try await repository.startOccurrence(choreId: chore.id, version: chore.version, idempotencyKey: key)
            } else if chore.actions?.canComplete == true, let occurrence = chore.occurrence {
                let request = ChoreActionRequest(version: chore.version, occurrenceVersion: occurrence.version, completionVersion: nil)
                result = try await repository.perform(choreId: chore.id, action: .complete(occurrence.id), request: request, idempotencyKey: key)
            } else { return }
            if let index = chores.firstIndex(where: { $0.id == chore.id }), result.version >= chores[index].version {
                chores[index] = result
            }
            retryKeys[chore.id] = nil
            successCount += 1
        } catch { errorMessage = error.localizedDescription }
    }

    /// Deletes a chore and drops it from the list right away.
    func delete(_ chore: ChoreResponse) async -> Bool {
        guard acting.insert(chore.id).inserted else { return false }
        defer { acting.remove(chore.id) }
        let key = retryKeys[chore.id].flatMap { $0.0 == chore.version ? $0.1 : nil } ?? UUID()
        retryKeys[chore.id] = (chore.version, key)
        do {
            try await repository.delete(choreId: chore.id, version: chore.version, idempotencyKey: key)
            chores.removeAll { $0.id == chore.id }
            retryKeys[chore.id] = nil
            successCount += 1
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    /// The current user's permissions in the chore's household.
    func permissions(for chore: ChoreResponse, userId: UUID?) -> [HouseholdPermission] {
        households.first { $0.id == chore.householdId }?
            .members.first { $0.userId == userId }?.householdRole.permissions ?? []
    }

    func household(_ id: UUID) async throws -> HouseholdResponse { try await householdRepository.get(householdId: id) }

    func history(page: Int) async throws -> [ChoreHistoryEntry] { try await repository.history(choreId: nil, page: page) }

    var groups: [HouseholdGroup] {
        let names = Dictionary(households.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        return Dictionary(grouping: chores, by: \.householdId).map { id, chores in
            HouseholdGroup(id: id, name: names[id], chores: chores)
        }.sorted {
            let order = ($0.name ?? "").localizedStandardCompare($1.name ?? "")
            return order == .orderedSame ? $0.id.uuidString < $1.id.uuidString : order == .orderedAscending
        }
    }

    private(set) var isLoading = false
    var errorMessage: String?
    @ObservationIgnored private let repository: any ChoreRepositoryProtocol

    @ObservationIgnored private let householdRepository: any HouseholdRepositoryProtocol

    init(repository: any ChoreRepositoryProtocol, householdRepository: any HouseholdRepositoryProtocol) {
        self.householdRepository = householdRepository
        self.repository = repository
    }

    @ObservationIgnored private var currentLoad = UUID()
    private var lastRevision: Int?

    func load(revision: Int? = nil, refreshHouseholds: Bool = false) async {
        if let revision, revision == lastRevision { return }
        let request = UUID()
        currentLoad = request
        isLoading = true
        errorMessage = nil
        defer { if currentLoad == request { isLoading = false } }
        do {
            async let choreResponse = repository.overview()
            let needsHouseholds = households.isEmpty || refreshHouseholds
            async let householdResponse = needsHouseholds ? try? householdRepository.getSummaries() : households
            let (response, summaries) = try await (choreResponse, householdResponse)
            try Task.checkCancellation()
            guard currentLoad == request else { return }
            let existing = Dictionary(uniqueKeysWithValues: chores.map { ($0.id, $0) })
            chores = response.map { item in
                if let cached = existing[item.id], cached.version > item.version { return cached }
                return item
            }
            if let summaries { households = summaries }
            if let revision { lastRevision = revision }
        } catch is CancellationError {
        } catch {
            guard currentLoad == request, !Task.isCancelled else { return }
            errorMessage = error.localizedDescription
        }
    }
}
