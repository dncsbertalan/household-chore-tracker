import Foundation

/// Error payloads: plain `{message}` bodies and RFC 7807 problem details (`detail`).
nonisolated struct ErrorResponse: Decodable, Sendable {
    let message: String?
    let detail: String?
}
