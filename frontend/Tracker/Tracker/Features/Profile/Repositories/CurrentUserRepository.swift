//
//  CurrentUserRepositoryProtocol.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 08..
//

import Foundation
import UniformTypeIdentifiers

nonisolated struct CurrentUserRepository: CurrentUserRepositoryProtocol {
    private let apiClient: APIClient

    init(apiClient: APIClient) { self.apiClient = apiClient }

    func uploadProfileImage(_ data: Data) async throws -> CurrentUserResponse {
        try await apiClient.uploadImage(data, type: .jpeg, endpoint: "api/v1/users/me/profile-image", method: .put)
    }

    func getCurrentUser() async throws -> CurrentUserResponse {
        try await apiClient.request(endpoint: "api/v1/users/me")
    }
}
