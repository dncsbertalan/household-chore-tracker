//
//  HouseholdsViewModel.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 16..
//

import Foundation
import Observation

/// The households list and the invitation badge, read from the shared store.
@Observable
@MainActor
final class HouseholdsViewModel {
    var summariesErrorMessage: String?
    var invitationsErrorMessage: String?
    @ObservationIgnored private let store: DataStore

    init(store: DataStore) {
        self.store = store
    }

    var householdSummaries: [HouseholdSummaryResponse] { store.householdSummaries.value(for: .all) ?? [] }
    var householdInvitations: [HouseholdInvitationResponse] { store.invitationInbox.value(for: .all) ?? [] }
    var isLoadingSummaries: Bool { store.householdSummaries.isLoading(.all) }
    var isLoadingInvitations: Bool { store.invitationInbox.isLoading(.all) }
    /// Change when the households or invitations go stale; the screen keys its refresh on them.
    var summariesToken: Int { store.householdSummaries.token(for: .all) }
    var invitationsToken: Int { store.invitationInbox.token(for: .all) }

    func load(force: Bool = false) async {
        async let summaries: Void = loadSummaries(force: force)
        async let invitations: Void = loadInvitations(force: force)
        _ = await (summaries, invitations)
    }

    func loadSummaries(force: Bool = false) async {
        summariesErrorMessage = nil
        do {
            if force { try await store.householdSummaries.refresh(.all) } else { try await store.householdSummaries.ensureFresh(.all) }
        } catch is CancellationError {
        } catch {
            guard !Task.isCancelled else { return }
            summariesErrorMessage = error.localizedDescription
        }
    }

    func loadInvitations(force: Bool = false) async {
        invitationsErrorMessage = nil
        do {
            if force { try await store.invitationInbox.refresh(.all) } else { try await store.invitationInbox.ensureFresh(.all) }
        } catch is CancellationError {
        } catch {
            guard !Task.isCancelled else { return }
            invitationsErrorMessage = error.localizedDescription
        }
    }
}
