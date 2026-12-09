//
//  CurrentUserResponse.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 08..
//

import Foundation

nonisolated struct CurrentUserResponse: Codable, Identifiable, Sendable {
    let id: UUID
    let email: String
    var profileImageUrl: URL? = nil
    let firstName: String
    let lastName: String
}
