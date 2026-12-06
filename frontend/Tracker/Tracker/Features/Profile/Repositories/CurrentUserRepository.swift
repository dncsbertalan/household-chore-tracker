//
//  CurrentUserRepositoryProtocol.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 08..
//

import Foundation

nonisolated struct CurrentUserRepository: CurrentUserRepositoryProtocol {
    private let apiClient: APIClient

    init(apiClient: APIClient) { self.apiClient = apiClient }

    func uploadProfileImage(_ data: Data) async throws -> CurrentUser {
        try await apiClient.uploadProfileImage(data)
    }

    func getCurrentUser() async throws -> CurrentUser {
        try await apiClient.request(endpoint: "api/v1/users/me")
    }
}
