import Foundation

/// The signed-in user's profile on disk, next to the cached households and chores.
extension SwiftDataSnapshotStore {
    private static let kind = "currentUser"
    private static let key = "me"

    func saveCurrentUser(_ user: CurrentUserResponse) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let payload = try? encoder.encode(user) else { return }
        save(kind: Self.kind, key: Self.key, payload: payload, fetchedAt: .now)
    }

    func currentUser() -> CurrentUserResponse? {
        guard let saved = snapshots(kind: Self.kind).first else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(CurrentUserResponse.self, from: saved.payload)
    }
}
