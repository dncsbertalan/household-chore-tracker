//
//  CurrentViewModel.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 08..
//

import Foundation
import Observation
import PhotosUI
import SwiftUI
import ImageIO
import UniformTypeIdentifiers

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
    
    private(set) var isUploading = false

    func changePicture(_ item: PhotosPickerItem) async {
        guard !isUploading else { return }
        let revision = appState.sessionRevision
        isUploading = true
        errorMessage = nil
        defer { isUploading = false }
        do {
            guard let bytes = try await item.loadTransferable(type: Data.self) else { throw CocoaError(.fileReadCorruptFile) }
            let jpeg = try await Self.preparePicture(bytes)
            try Task.checkCancellation()
            guard appState.isAuthenticated, appState.sessionRevision == revision else { return }
            let updated = try await userRepository.uploadProfileImage(jpeg)
            appState.updateCurrentUser(updated, revision: revision)
        } catch {
            if !Task.isCancelled { errorMessage = error.localizedDescription }
        }
    }

    @concurrent private static func preparePicture(_ data: Data) async throws -> Data {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 1024
              ] as CFDictionary) else { throw CocoaError(.fileReadCorruptFile) }
        let result = NSMutableData()
        guard let output = CGImageDestinationCreateWithData(result, UTType.jpeg.identifier as CFString, 1, nil)
        else { throw CocoaError(.fileWriteUnknown) }
        CGImageDestinationAddImage(output, image, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
        guard CGImageDestinationFinalize(output) else { throw CocoaError(.fileWriteUnknown) }
        return result as Data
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
