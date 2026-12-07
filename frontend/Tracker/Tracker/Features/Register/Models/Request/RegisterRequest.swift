import Foundation

nonisolated struct RegisterRequest: Encodable, Sendable {
    let email: String
    let password: String
    let firstName: String
    let lastName: String
}
