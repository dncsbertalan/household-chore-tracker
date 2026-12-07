import Network
import SwiftUI

@MainActor
@Observable
final class ServerEventCoordinator {
    private let notifications: InAppNotifications
    let chores: any ChoreRepositoryProtocol
    let invitations: any HouseholdInvitationRepositoryProtocol
    private(set) var choreRevision = 0
    private var detailRevisions: [UUID: Int] = [:]
    private var allDetailsRevision = 0

    func detailRevision(for id: UUID) -> Int { max(detailRevisions[id] ?? 0, allDetailsRevision) }

    private(set) var invitationRevision = 0
    /// Bumps when membership, roles or households change, so household screens reload.
    private(set) var householdRevision = 0
    private let monitor = NWPathMonitor()
    private let transport: WebSocketService
    private var monitoring = false
    private var revision: Int?

    init(transport: WebSocketService, notifications: InAppNotifications,
         chores: any ChoreRepositoryProtocol, invitations: any HouseholdInvitationRepositoryProtocol) {
        self.transport = transport
        self.notifications = notifications
        self.chores = chores
        self.invitations = invitations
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

    func invitationsChanged() { invitationRevision += 1 }
    func householdsChanged() { householdRevision += 1 }

    func choresChanged(_ id: UUID? = nil) {
        choreRevision += 1
        if let id { detailRevisions[id] = choreRevision }
        else { allDetailsRevision = choreRevision; detailRevisions.removeAll() }
    }

    func foregrounded() {
        choresChanged()
        invitationsChanged()
        householdsChanged()
    }
}
