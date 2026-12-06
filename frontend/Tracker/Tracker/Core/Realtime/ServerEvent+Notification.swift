import SwiftUI

extension ServerEvent {
    @MainActor
    func banner(open: @escaping (AppState.NotificationDestination) -> Void) -> InAppNotifications.Banner? {
        switch content {
        case .choreChanged: return nil
        case .invitationReceived(let invitation):
            return .init(id: eventId, title: "Household invitation",
                         message: "\(invitation.inviterDisplayName) invited you to join \(invitation.householdName).",
                         symbol: "person.badge.plus") { open(.invitations) }
        case .choreCompleted(let chore):
            return .init(id: eventId, title: "Chore completed", message: "\(chore.choreTitle) is complete.",
                         symbol: "checkmark.circle") { open(.chore(id: chore.choreId, approval: nil)) }
        case .approvalRequested(let chore):
            return .init(id: eventId, title: "Approval requested", message: "\(chore.choreTitle) is ready for your review.",
                         symbol: "checklist") { open(.chore(id: chore.choreId, approval: chore.completionId)) }
        }
    }
}
