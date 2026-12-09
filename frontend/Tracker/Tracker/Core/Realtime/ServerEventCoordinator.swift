import Network
import SwiftUI

@MainActor
@Observable
final class ServerEventCoordinator {
    private let notifications: InAppNotifications
    let chores: any ChoreRepositoryProtocol
    let invitations: any HouseholdInvitationRepositoryProtocol
    /// Events and local changes mark the store's entries stale; screens showing them refresh.
    let store: DataStore
    private let monitor = NWPathMonitor()
    private let transport: WebSocketService
    private var monitoring = false
    private var revision: Int?

    init(transport: WebSocketService, notifications: InAppNotifications,
         chores: any ChoreRepositoryProtocol, invitations: any HouseholdInvitationRepositoryProtocol, store: DataStore) {
        self.store = store
        self.transport = transport
        self.notifications = notifications
        self.chores = chores
        self.invitations = invitations
    }

    func monitorNetwork(for state: AppState) {
        guard !monitoring else { return }
        monitoring = true
        let connectivity = store.connectivity
        monitor.pathUpdateHandler = { @Sendable path in
            let online = path.status == .satisfied
            Task { @MainActor in
                connectivity.isOnline = online
                state.isOnline = online
            }
        }
        monitor.start(queue: DispatchQueue(label: "tracker.network"))
    }

    func update(state: AppState, foreground: Bool) {
        if revision != state.sessionRevision || !state.isAuthenticated {
            transport.stop()
            notifications.clear()
            // Signed out or a different user: nothing cached may leak into the new session.
            if revision != nil { store.clear() }
            revision = state.sessionRevision
        }
        guard state.isAuthenticated, foreground, state.isOnline else {
            transport.stop()
            return
        }
        let session = state.sessionRevision
        transport.start {
            self.invitationsChanged()
            self.householdsChanged()
            self.choresChanged()
        } onEvent: { event in
            guard state.isAuthenticated, state.sessionRevision == session else { return }
            self.refresh(for: event.content)
            if let banner = self.banner(for: event, open: { destination in
                guard state.isAuthenticated, state.sessionRevision == session else { return }
                state.open(destination)
            }) { self.notifications.enqueue(banner) }
        }
    }

    private func refresh(for content: ServerEventDto.Content) {
        switch content {
        case .choreChanged(let id): choresChanged(id)
        case .invitationReceived: invitationsChanged()
        case .activity(let kind, let activity) where kind.isChore: choresChanged(activity.choreId)
        case .activity(.invitationRevoked, _): invitationsChanged()
        case .activity:
            householdsChanged()
            choresChanged()
        }
    }

    func invitationsChanged() { store.invitationsChanged() }
    func householdsChanged() { store.householdsChanged() }
    func choresChanged(_ id: UUID? = nil) { store.choresChanged(id) }

    func foregrounded() {
        choresChanged()
        invitationsChanged()
        householdsChanged()
    }
}
