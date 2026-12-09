import Foundation

/// What the user is trying to do, for deciding whether it works without a connection.
///
/// Offline the app keeps what people do day to day: looking at chores and households, completing and starting
/// chores and creating them by hand. Everything else, such as approvals, editing, settings, members, roles,
/// invitations, the assistants and the profile, needs the server and waits until the device is back online.
nonisolated enum OfflineCapability: Sendable {
    case viewChores
    case completeChore
    case startChore
    case createChore
    case requiresConnection

    var isAvailableOffline: Bool { self != .requiresConnection }
}

extension AppState {
    /// Whether the action can be used right now.
    func allows(_ capability: OfflineCapability) -> Bool {
        isOnline || capability.isAvailableOffline
    }
}
