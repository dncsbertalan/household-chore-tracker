//
//  CurrentUserRepositoryProtocol.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 08..
//

import Foundation

nonisolated protocol CurrentUserRepositoryProtocol: Sendable {
    func uploadProfileImage(_ data: Data) async throws -> CurrentUser
    func getCurrentUser() async throws -> CurrentUser
}
