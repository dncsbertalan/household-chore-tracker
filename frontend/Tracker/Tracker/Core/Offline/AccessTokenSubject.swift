import Foundation

/// Reads the user id from a JWT access token, so the user's offline data can be opened before the profile loads,
/// even without a connection. Only the payload is read; the token is not verified here, the server does that.
nonisolated enum AccessTokenSubject {
    static func userId(from token: String) -> UUID? {
        let parts = token.split(separator: ".")
        guard parts.count == 3 else { return nil }

        var payload = parts[1].replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        payload += String(repeating: "=", count: (4 - payload.count % 4) % 4)

        guard let data = Data(base64Encoded: payload),
              let claims = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let subject = claims["sub"] as? String else { return nil }
        return UUID(uuidString: subject)
    }
}
