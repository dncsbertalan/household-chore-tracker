import Foundation

/// The CSRF header the auth endpoints expect, fetched from `api/v1/auth/csrf`.
nonisolated struct CSRFTokenResponse: Decodable, Sendable {
    let headerName: String
    let token: String
}
