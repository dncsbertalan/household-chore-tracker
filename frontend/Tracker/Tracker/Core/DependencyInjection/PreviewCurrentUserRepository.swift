//
//  PreviewCurrentUserRepository.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 15..
//

import Foundation

struct PreviewCurrentUserRepository: CurrentUserRepositoryProtocol {

    func uploadProfileImage(_ data: Data) async throws -> CurrentUserResponse { try await getCurrentUser() }
    func removeProfileImage() async throws -> CurrentUserResponse { try await getCurrentUser() }

    func getCurrentUser() async throws -> CurrentUserResponse {
        CurrentUserResponse(
            id: UUID(),
            email: "alex.morgan@example.com",
            firstName: "Alex",
            lastName: "Morgan"
        )
    }
}
