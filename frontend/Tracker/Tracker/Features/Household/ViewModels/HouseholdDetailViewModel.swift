//
//  HouseholdDetailViewModel.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 18..
//

import Foundation
import Observation

@Observable
@MainActor
final class HouseholdDetailViewModel {
    private(set) var household: HouseholdResponse?
    private(set) var isLoading = false
    /// Set when the household was deleted or the user lost access to it.
    private(set) var isGone = false
    var errorMessage: String?
    private(set) var chores: [ChoreResponse] = []
    private(set) var isLoadingChores = false
    private(set) var choresErrorMessage: String?
    @ObservationIgnored private let choreRepository: any ChoreRepositoryProtocol

    @ObservationIgnored
    private let householdRepository: any HouseholdRepositoryProtocol

    @ObservationIgnored private let householdId: UUID
    
    init(householdId: UUID, householdRepository: any HouseholdRepositoryProtocol, choreRepository: any ChoreRepositoryProtocol) {
        self.choreRepository = choreRepository
        self.householdId = householdId
        self.householdRepository = householdRepository
    }

    func load() async {
        await loadHousehold()
        await loadChores()
    }

    func loadChores() async {
        guard !isLoadingChores else { return }
        isLoadingChores = true
        choresErrorMessage = nil
        defer { isLoadingChores = false }
        do {
            let response = try await choreRepository.getAll(householdId: householdId)
            try Task.checkCancellation()
            chores = response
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
        do {
            let result: ChoreResponse
            if chore.actions?.canCreateOccurrence == true {
                result = try await choreRepository.startOccurrence(choreId: chore.id, version: chore.version, idempotencyKey: UUID())
            } else if let occurrence = chore.occurrence, chore.actions?.canComplete == true {
                let request = ChoreActionRequest(version: chore.version, occurrenceVersion: occurrence.version, completionVersion: nil)
                result = try await choreRepository.perform(choreId: chore.id, action: .complete(occurrence.id), request: request,
                                                           idempotencyKey: UUID())
            } else { return }
            if let index = chores.firstIndex(where: { $0.id == chore.id }) { chores[index] = result }
            successCount += 1
        } catch { actionErrorMessage = error.localizedDescription }
    }

    func delete(_ chore: ChoreResponse) async -> Bool {
        guard acting.insert(chore.id).inserted else { return false }
        defer { acting.remove(chore.id) }
        do {
            try await choreRepository.delete(choreId: chore.id, version: chore.version, idempotencyKey: UUID())
            chores.removeAll { $0.id == chore.id }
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

    /// Chores ordered like the Chores tab: overdue first, finished ones last.
    func sortedChores(now: Date = .now) -> [ChoreResponse] {
        let order = Dictionary(uniqueKeysWithValues: ChoreSection.allCases.enumerated().map { ($1, $0) })
        return chores.sorted { lhs, rhs in
            let left = lhs.section(at: now).flatMap { order[$0] } ?? .max
            let right = rhs.section(at: now).flatMap { order[$0] } ?? .max
            if left != right { return left < right }
            return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
        }
    }

    private func loadHousehold() async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        
        defer { isLoading = false }
        
        do {
            let response = try await householdRepository.get(householdId: householdId)
            try Task.checkCancellation()
            household = response
        } catch is CancellationError {
        } catch {
            guard !Task.isCancelled else { return }
            switch error {
            case APIError.forbidden where household != nil, APIError.notFound where household != nil: isGone = true
            default: errorMessage = error.localizedDescription
            }
        }
    }
}
