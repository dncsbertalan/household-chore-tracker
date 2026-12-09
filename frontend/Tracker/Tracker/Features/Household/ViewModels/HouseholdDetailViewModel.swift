//
//  HouseholdDetailViewModel.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 18..
//

import Foundation
import Observation

/// A household's screen: the household and its chores come from the shared store, so a screen pushed again shows
/// them right away. Also used by the household's all-chores screen.
@Observable
@MainActor
final class HouseholdDetailViewModel {
    /// Set when the household was deleted or the user lost access to it.
    private(set) var isGone = false
    var errorMessage: String?
    private(set) var choresErrorMessage: String?

    @ObservationIgnored let householdId: UUID
    @ObservationIgnored private let store: DataStore
    @ObservationIgnored private let choreRepository: any ChoreRepositoryProtocol
    /// Completes and starts chores while offline; nil where offline changes aren't supported, such as previews.
    @ObservationIgnored private let offline: OfflineChoreActions?

    init(householdId: UUID, store: DataStore, choreRepository: any ChoreRepositoryProtocol,
         offline: OfflineChoreActions? = nil) {
        self.householdId = householdId
        self.store = store
        self.choreRepository = choreRepository
        self.offline = offline
    }

    var household: HouseholdResponse? { store.households.value(for: householdId) }
    var chores: [ChoreResponse] { store.householdChores.value(for: householdId) ?? [] }

    /// The household as the households list knows it, so the title and toolbar are right before the full household loads.
    private var summary: HouseholdSummaryResponse? {
        store.householdSummaries.value(for: .all)?.first { $0.id == householdId }
    }
    var title: String { household?.name ?? summary?.name ?? "" }

    /// The user's permissions here, from the household or, until it loads, from the households list.
    func permissions(userId: UUID?) -> [HouseholdPermission] {
        household?.me.householdRole.permissions
            ?? summary?.members.first { $0.userId == userId }?.householdRole.permissions ?? []
    }
    var isLoading: Bool { store.households.isLoading(householdId) }
    var isLoadingChores: Bool { store.householdChores.isLoading(householdId) }
    /// Change when the household or its chores go stale; screens key their refresh tasks on them.
    var householdToken: Int { store.households.token(for: householdId) }
    var choresToken: Int { store.householdChores.token(for: householdId) }

    /// Brings the household and its chores up to date. `force` skips the cache, for pull to refresh.
    func load(force: Bool = false) async {
        async let household: Void = loadHousehold(force: force)
        async let chores: Void = loadChores(force: force)
        _ = await (household, chores)
    }

    func loadHousehold(force: Bool = false) async {
        let hadHousehold = household != nil
        errorMessage = nil
        do {
            if force { try await store.households.refresh(householdId) } else { try await store.households.ensureFresh(householdId) }
        } catch is CancellationError {
        } catch {
            guard !Task.isCancelled else { return }
            switch error {
            case APIError.forbidden where hadHousehold, APIError.notFound where hadHousehold:
                store.removeHousehold(householdId)
                isGone = true
            default: errorMessage = error.localizedDescription
            }
        }
    }

    func loadChores(force: Bool = false) async {
        choresErrorMessage = nil
        do {
            if force { try await store.householdChores.refresh(householdId) } else { try await store.householdChores.ensureFresh(householdId) }
        } catch is CancellationError {
        } catch {
            guard !Task.isCancelled else { return }
            choresErrorMessage = error.localizedDescription
        }
    }

    private(set) var acting: Set<UUID> = []
    /// Errors from completing, starting or deleting a chore in the list.
    var actionErrorMessage: String?
    private(set) var successCount = 0

    /// Starts or completes a chore from the list.
    func act(on chore: ChoreResponse) async {
        guard acting.insert(chore.id).inserted else { return }
        defer { acting.remove(chore.id) }

        if let offline, offline.isOffline {
            await offline.act(on: chore)
            successCount += 1
            return
        }

        do {
            let result: ChoreResponse
            if chore.actions?.canCreateOccurrence == true {
                result = try await choreRepository.startOccurrence(choreId: chore.id, version: chore.version, idempotencyKey: UUID())
            } else if let occurrence = chore.occurrence, chore.actions?.canComplete == true {
                let request = ChoreActionRequest(version: chore.version, occurrenceVersion: occurrence.version, completionVersion: nil)
                result = try await choreRepository.perform(choreId: chore.id, action: .complete(occurrence.id), request: request,
                                                           idempotencyKey: UUID())
            } else { return }
            store.apply(result)
            successCount += 1
        } catch { actionErrorMessage = error.localizedDescription }
    }

    func delete(_ chore: ChoreResponse) async -> Bool {
        guard acting.insert(chore.id).inserted else { return false }
        defer { acting.remove(chore.id) }
        do {
            try await choreRepository.delete(choreId: chore.id, version: chore.version, idempotencyKey: UUID())
            store.removeChore(chore.id)
            successCount += 1
            return true
        } catch {
            actionErrorMessage = error.localizedDescription
            return false
        }
    }

    /// Number of chores each member is assigned to, for the member rows.
    var choreCounts: [UUID: Int] {
        chores.reduce(into: [:]) { counts, chore in
            for id in chore.assignedMemberIds { counts[id, default: 0] += 1 }
        }
    }

    /// Chores still to do, grouped and ordered like the Chores tab.
    func activeSections(filter: HouseholdChoreFilter = .all, now: Date = .now) -> [(section: ChoreSection, items: [ChoreResponse])] {
        HouseholdChoreGrouping.activeSections(chores, filter: filter, me: household?.me.id, now: now)
    }

    // MARK: Finished chores

    /// Approved completions in this household, newest first, loaded a page at a time.
    private(set) var completions: [ChoreHistoryEntryResponse] = []
    private(set) var isLoadingCompletions = false
    private(set) var hasMoreCompletions = true
    private(set) var completionsErrorMessage: String?
    @ObservationIgnored private var completionsPage = 0
    @ObservationIgnored private static let completionsPageSize = 50

    /// Loads the first page again, or the next one when `more` is set.
    func loadCompletions(more: Bool = false) async {
        guard !isLoadingCompletions, !more || hasMoreCompletions else { return }
        isLoadingCompletions = true
        completionsErrorMessage = nil
        defer { isLoadingCompletions = false }
        let page = more ? completionsPage + 1 : 0
        do {
            let fetched = try await choreRepository.history(choreId: nil, householdId: householdId, page: page)
            try Task.checkCancellation()
            // The server already narrows to this household; filtering again keeps older servers from mixing households in.
            let entries = fetched.filter { $0.householdId == householdId }
            if more {
                let known = Set(completions.map(\.id))
                completions += entries.filter { !known.contains($0.id) }
            } else {
                completions = entries
            }
            completionsPage = page
            hasMoreCompletions = fetched.count >= Self.completionsPageSize
        } catch is CancellationError {
        } catch {
            guard !Task.isCancelled else { return }
            completionsErrorMessage = error.localizedDescription
        }
    }
}
