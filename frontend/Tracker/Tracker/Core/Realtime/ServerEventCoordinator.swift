import Network
import SwiftUI

@MainActor
@Observable
final class ServerEventCoordinator {
    private let notifications: InAppNotifications
    private(set) var choreRevision = 0
    private var detailRevisions: [UUID: Int] = [:]
    private var allDetailsRevision = 0

    func detailRevision(for id: UUID) -> Int { max(detailRevisions[id] ?? 0, allDetailsRevision) }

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
            self.choresChanged()
        } onEvent: { event in
            guard state.isAuthenticated, state.sessionRevision == session else { return }
            if case .invitationReceived = event.content { self.invitationRevision += 1 }
            switch event.content {
            case .choreChanged(let id): self.choresChanged(id)
            case .choreCompleted(let change), .approvalRequested(let change): self.choresChanged(change.choreId)
            case .invitationReceived: break
            }
            if let banner = event.banner(open: { destination in
                guard state.isAuthenticated, state.sessionRevision == session else { return }
                state.open(destination)
            }) { self.notifications.enqueue(banner) }
        }
    }

    func choresChanged(_ id: UUID? = nil) {
        choreRevision += 1
        if let id { detailRevisions[id] = choreRevision }
        else { allDetailsRevision = choreRevision; detailRevisions.removeAll() }
    }

    func foregrounded() {
        choresChanged()
        invitationRevision += 1
    }
}
