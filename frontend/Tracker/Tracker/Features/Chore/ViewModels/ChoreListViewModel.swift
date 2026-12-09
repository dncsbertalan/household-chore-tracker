import Foundation
import Observation

@Observable
@MainActor
final class ChoreListViewModel {
    var chores: [ChoreResponse] { store.choreOverview.value(for: .all) ?? [] }
    var households: [HouseholdSummaryResponse] { store.householdSummaries.value(for: .all) ?? [] }
    var isLoading: Bool { store.choreOverview.isLoading(.all) }
    /// Changes when the user's chores go stale; the Chores tab keys its refresh on it.
    var token: Int { store.choreOverview.token(for: .all) }

    struct HouseholdGroup: Identifiable {
        let id: UUID
        let name: String?
        let chores: [ChoreResponse]
    }

    private(set) var acting: Set<UUID> = []
    private(set) var successCount = 0
    @ObservationIgnored private var retryKeys: [UUID: (Int64, UUID)] = [:]

    /// The current user's chores, grouped by urgency. Chores assigned only to others are left out.
    func sections(now: Date, userId: UUID?) -> [(section: ChoreSection, items: [ChoreResponse])] {
        var buckets: [ChoreSection: [ChoreResponse]] = [:]
        let mine = Set(households.flatMap(\.members).filter { $0.userId == userId }.map(\.id))
        for chore in chores {
            guard let section = chore.section(at: now) else { continue }
            let ids = section == .idle ? chore.assignedMemberIds : chore.occurrence?.assignedMemberIds ?? chore.assignedMemberIds
            guard !mine.isDisjoint(with: ids) || chore.assignedMembers.contains(where: {
                $0.userId == userId && ids.contains($0.id)
            }) else { continue }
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

        if let offline, offline.isOffline {
            await offline.act(on: chore)
            successCount += 1
            return
        }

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
            store.apply(result)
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
            store.removeChore(chore.id)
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

    func household(_ id: UUID) async throws -> HouseholdResponse { try await store.households.ensureFresh(id) }

    func history(page: Int) async throws -> [ChoreHistoryEntryResponse] { try await repository.history(choreId: nil, householdId: nil, page: page) }

    var groups: [HouseholdGroup] {
        let names = Dictionary(households.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        return Dictionary(grouping: chores, by: \.householdId).map { id, chores in
            HouseholdGroup(id: id, name: names[id], chores: chores)
        }.sorted {
            let order = ($0.name ?? "").localizedStandardCompare($1.name ?? "")
            return order == .orderedSame ? $0.id.uuidString < $1.id.uuidString : order == .orderedAscending
        }
    }

    var errorMessage: String?
    @ObservationIgnored private let repository: any ChoreRepositoryProtocol
    @ObservationIgnored private let store: DataStore
    /// Completes and starts chores while offline; nil where offline changes aren't supported, such as previews.
    @ObservationIgnored private let offline: OfflineChoreActions?

    init(store: DataStore, repository: any ChoreRepositoryProtocol, offline: OfflineChoreActions? = nil) {
        self.store = store
        self.repository = repository
        self.offline = offline
    }

    /// Brings the user's chores and households up to date. `force` skips the cache, for pull to refresh.
    func load(force: Bool = false) async {
        errorMessage = nil
        // Households only label and permit chores here, so a failure there doesn't block the list.
        async let summaries: Void = loadHouseholds(force: force)
        do {
            if force { try await store.choreOverview.refresh(.all) } else { try await store.choreOverview.ensureFresh(.all) }
        } catch is CancellationError {
        } catch {
            if !Task.isCancelled { errorMessage = error.localizedDescription }
        }
        await summaries
    }

    private func loadHouseholds(force: Bool) async {
        if force { _ = try? await store.householdSummaries.refresh(.all) } else { _ = try? await store.householdSummaries.ensureFresh(.all) }
    }
}
