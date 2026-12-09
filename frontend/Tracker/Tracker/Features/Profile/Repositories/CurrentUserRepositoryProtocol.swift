//
//  CurrentUserRepositoryProtocol.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 08..
//

import Foundation

nonisolated protocol CurrentUserRepositoryProtocol: Sendable {
    func uploadProfileImage(_ data: Data) async throws -> CurrentUserResponse
    /// Goes back to the initials avatar.
    func removeProfileImage() async throws -> CurrentUserResponse
    func getCurrentUser() async throws -> CurrentUserResponse
}
