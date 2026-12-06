import Network
import SwiftUI

@MainActor
@Observable
final class ServerEventCoordinator {
    let notifications = InAppNotifications()
    private(set) var invitationRevision = 0
    private let monitor = NWPathMonitor()
    private let transport: WebSocketService
    private var monitoring = false
    private var revision: Int?
    private var seen = Set<UUID>()

    init(client: APIClient) {
        transport = WebSocketService(client: client)
    }

    func monitorNetwork(for state: AppState) {
        guard !monitoring else { return }
        monitoring = true
        monitor.pathUpdateHandler = { @Sendable path in
            let online = path.status == .satisfied
            Task { @MainActor in state.isOnline = online }
        }
        monitor.start(queue: DispatchQueue(label: "tracker.network"))
    }

    func update(state: AppState, foreground: Bool) {
        if revision != state.sessionRevision || !state.isAuthenticated {
            transport.stop()
            seen.removeAll()
            notifications.clear()
            revision = state.sessionRevision
        }
        guard state.isAuthenticated, foreground, state.isOnline else {
            transport.stop()
            return
        }
        let session = state.sessionRevision
        transport.start {
            self.invitationRevision += 1
        } onEvent: { event in
            guard state.isAuthenticated, state.sessionRevision == session,
                  self.seen.insert(event.eventId).inserted else { return }
            switch event.content {
            case .invitationReceived(let invitation):
                self.invitationRevision += 1
                self.notifications.enqueue(.init(id: event.eventId, title: "Household invitation",
                    message: "\(invitation.inviterDisplayName) invited you to join \(invitation.householdName).") {
                        guard state.isAuthenticated, state.sessionRevision == session else { return }
                        state.openHouseholdInvitations()
                    })
            }
        }
    }

    func foregrounded() {
        invitationRevision += 1
    }
}
