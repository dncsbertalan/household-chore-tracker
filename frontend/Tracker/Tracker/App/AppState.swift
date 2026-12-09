//
//  AppState.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 07..
//

import Foundation
import Observation

@MainActor
@Observable
final class AppState {
    var selectedTab: Tab = .household
    enum NotificationDestination: Hashable {
        case invitations
        case households
        case household(UUID)
        case chore(id: UUID, approval: UUID?)
    }
    var notificationDestination: NotificationDestination?
    var selectedHouseholdId: UUID? = nil
    
    var sessionRevision = 0
    var isAuthenticated = false
    
    private(set) var currentUser: CurrentUserResponse?
    private(set) var currentUserError: String?
    var currentUserId: UUID? { currentUser?.id }

    var isOnline = false
    
    func open(_ destination: NotificationDestination) {
        notificationDestination = destination
        switch destination {
        case .invitations, .households, .household: selectedTab = .household
        case .chore: selectedTab = .chores
        }
    }

    func authenticationSucceeded() {
        notificationDestination = nil
        sessionRevision += 1
        currentUser = nil
        currentUserError = nil
        isAuthenticated = true
    }
    
    func authenticationEnded() {
        notificationDestination = nil
        sessionRevision += 1
        isAuthenticated = false
        currentUser = nil
        currentUserError = nil
        selectedHouseholdId = nil
    }

    func updateCurrentUser(_ user: CurrentUserResponse, revision: Int) {
        guard isAuthenticated, sessionRevision == revision, currentUserId == user.id else { return }
        currentUser = user
    }

    /// Shows the profile saved on the device until the server's copy loads, for example after an offline launch.
    func restoreCurrentUser(_ user: CurrentUserResponse) {
        guard isAuthenticated, currentUser == nil else { return }
        currentUser = user
    }

    func loadCurrentUser(from repository: any CurrentUserRepositoryProtocol) async {
        guard isAuthenticated else { return }
        let revision = sessionRevision
        let previousImageURL = currentUser?.profileImageUrl
        currentUserError = nil
        do {
            let user = try await repository.getCurrentUser()
            try Task.checkCancellation()
            guard isAuthenticated, revision == sessionRevision else { return }
            // A profile upload may have completed while this read was in flight.
            guard currentUser?.profileImageUrl == previousImageURL else { return }
            currentUser = user
        } catch {
            guard !Task.isCancelled, isAuthenticated, revision == sessionRevision else { return }
            currentUserError = error.localizedDescription
        }
    }

    func restoreAuthentication(from tokenStore: any TokenStoreProtocol) async {
        let revision = sessionRevision
        do {
            let tokens = try await tokenStore.load()
            // A startup read must not overwrite a login or logout that completed while it waited.
            guard revision == sessionRevision else { return }
            let now = Date()
            isAuthenticated = tokens.map {
                $0.refreshPending != true && ($0.accessExpiresAt > now || $0.refreshExpiresAt > now)
            } ?? false
            if !isAuthenticated {
                currentUser = nil
                currentUserError = nil
            }
        } catch {
            // An unavailable Keychain does not establish a session.
            guard revision == sessionRevision else { return }

            isAuthenticated = false
            currentUser = nil
            currentUserError = nil
        }
    }
    
    enum Tab: Hashable {
        case household
        case chores
        case profile
    }
}
