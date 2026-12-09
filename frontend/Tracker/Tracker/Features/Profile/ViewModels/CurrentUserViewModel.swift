//
//  CurrentViewModel.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 08..
//

import Foundation
import Observation

@MainActor
@Observable
final class CurrentUserViewModel {
    var user: CurrentUserResponse? { appState.currentUser }
    private(set) var isLoading = false
    private(set) var isLoggingOut = false
    private(set) var errorMessage: String?
    
    @ObservationIgnored
    private let userRepository: any CurrentUserRepositoryProtocol
    @ObservationIgnored
    private let authService: any AuthenticationServiceProtocol
    
    @ObservationIgnored
    private let appState: AppState
    /// The user's offline data, deleted on sign-out.
    @ObservationIgnored
    private let offlineSync: OfflineSync?

    /// Offline changes that haven't reached the server; signing out now would lose them.
    var pendingChangeCount: Int { offlineSync?.pendingCount ?? 0 }

    init(userRepository: any CurrentUserRepositoryProtocol, authService: any AuthenticationServiceProtocol, appState: AppState,
         offlineSync: OfflineSync? = nil) {
        self.userRepository = userRepository
        self.authService = authService
        self.appState = appState
        self.offlineSync = offlineSync
    }

    /// Tries to send waiting offline changes before the user signs out.
    func syncPendingChanges() async {
        await offlineSync?.syncNow()
    }
    
    /// Saves a new profile picture, already prepared by `PictureJPEG`.
    func changePicture(_ jpeg: Data) async throws {
        try await updatePicture { try await self.userRepository.uploadProfileImage(jpeg) }
    }

    func removePicture() async throws {
        try await updatePicture { try await self.userRepository.removeProfileImage() }
    }

    /// Applies the server's answer only to the session that asked for it.
    private func updatePicture(_ request: () async throws -> CurrentUserResponse) async throws {
        let revision = appState.sessionRevision
        let updated = try await request()
        guard appState.isAuthenticated, appState.sessionRevision == revision else { throw CancellationError() }
        appState.updateCurrentUser(updated, revision: revision)
    }

    func logout() async {
        guard !isLoggingOut else { return }
        
        isLoggingOut = true
        defer { isLoggingOut = false }
                
        do {
            try await authService.logout()
            try Task.checkCancellation()

            // Saved data and unsent changes belong to this account only.
            await offlineSync?.discardAndClose()
            
            // Update global application state
            appState.authenticationEnded()

        } catch is CancellationError {
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func load() async {
        guard !isLoading else { return }

        errorMessage = nil

        isLoading = true
        defer { isLoading = false }

        await appState.loadCurrentUser(from: userRepository)
        errorMessage = appState.currentUserError
    }
}
