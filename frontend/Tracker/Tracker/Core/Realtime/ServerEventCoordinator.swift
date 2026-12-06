import Network
import SwiftUI

@MainActor
@Observable
final class ServerEventCoordinator {
    private let notifications: InAppNotifications
    private(set) var choreRevision = 0
    private(set) var invitationRevision = 0
    private let monitor = NWPathMonitor()
    private let transport: WebSocketService
    private var monitoring = false
    private var revision: Int?

    init(transport: WebSocketService, notifications: InAppNotifications) {
        self.transport = transport
        self.notifications = notifications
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
            self.choreRevision += 1
        } onEvent: { event in
            guard state.isAuthenticated, state.sessionRevision == session else { return }
            if case .invitationReceived = event.content { self.invitationRevision += 1 }
            switch event.content {
            case .choreChanged, .choreCompleted, .approvalRequested: self.choreRevision += 1
            case .invitationReceived: break
            }
            if let banner = event.banner(open: { destination in
                guard state.isAuthenticated, state.sessionRevision == session else { return }
                state.open(destination)
            }) { self.notifications.enqueue(banner) }
        }
    }

    func choresChanged() { choreRevision += 1 }

    func foregrounded() {
        choreRevision += 1
        invitationRevision += 1
    }
}
