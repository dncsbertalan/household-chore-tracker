import Foundation

nonisolated struct RefreshTokenRequest: Encodable, Sendable {
    let refreshToken: String
}
