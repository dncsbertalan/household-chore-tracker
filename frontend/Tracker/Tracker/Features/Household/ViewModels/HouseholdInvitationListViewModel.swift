//
//  HouseholdInvitationListViewModel.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 17..
//

import Foundation
import Observation

@Observable
@MainActor
final class HouseholdInvitationListViewModel {

    private(set) var processingInvitationIDs: Set<UUID> = []
    private var completedInvitationIDs: Set<UUID> = []
    private var acceptKeys: [UUID: UUID] = [:]
    private var declineKeys: [UUID: UUID] = [:]

    /// The last load failed; the list may be stale or empty.
    private(set) var loadFailed = false
    var errorMessage: String?
    
    @ObservationIgnored
    private let householdInvitationRepository: any HouseholdInvitationRepositoryProtocol
    @ObservationIgnored private let store: DataStore

    init(store: DataStore, householdInvitationRepository: any HouseholdInvitationRepositoryProtocol) {
        self.store = store
        self.householdInvitationRepository = householdInvitationRepository
    }

    /// The inbox, without invitations answered here: a response from before the answer must not bring them back.
    var householdInvitations: [HouseholdInvitationResponse] {
        (store.invitationInbox.value(for: .all) ?? []).filter { !completedInvitationIDs.contains($0.id) }
    }
    var isLoading: Bool { store.invitationInbox.isLoading(.all) }
    /// Whether the inbox has been fetched at least once, so an empty state isn't shown before the first answer.
    var hasLoaded: Bool { store.invitationInbox.value(for: .all) != nil }
    var token: Int { store.invitationInbox.token(for: .all) }

    func load(force: Bool = false) async {
        errorMessage = nil
        do {
            if force { try await store.invitationInbox.refresh(.all) } else { try await store.invitationInbox.ensureFresh(.all) }
            loadFailed = false
        } catch is CancellationError {
        } catch {
            guard !Task.isCancelled else { return }
            loadFailed = true
            errorMessage = error.localizedDescription
        }
    }

    func accept(_ invitation: HouseholdInvitationResponse) async {
        await respond(to: invitation, accepting: true)
    }

    func decline(_ invitation: HouseholdInvitationResponse) async {
        await respond(to: invitation, accepting: false)
    }

    private func respond(to invitation: HouseholdInvitationResponse, accepting: Bool) async {
        guard invitation.status == .pending,
              !completedInvitationIDs.contains(invitation.id),
              processingInvitationIDs.insert(invitation.id).inserted else { return }
        
        defer { processingInvitationIDs.remove(invitation.id) }
        
        errorMessage = nil

        do {
            // Keep the same key when retrying an action whose outcome is uncertain.
            if accepting {
                let key = acceptKeys[invitation.id] ?? UUID()
                acceptKeys[invitation.id] = key
                try await householdInvitationRepository.accept(invitationId: invitation.id, idempotencyKey: key)
            } else {
                let key = declineKeys[invitation.id] ?? UUID()
                declineKeys[invitation.id] = key
                try await householdInvitationRepository.decline(invitationId: invitation.id, idempotencyKey: key)
            }
            
            completedInvitationIDs.insert(invitation.id)
            store.invitationInbox.update(.all) { $0.removeAll { $0.id == invitation.id } }
            acceptKeys[invitation.id] = nil
            declineKeys[invitation.id] = nil
        } catch is CancellationError {
        } catch {
            guard !Task.isCancelled else { return }
            errorMessage = error.localizedDescription
        }
    }

}
