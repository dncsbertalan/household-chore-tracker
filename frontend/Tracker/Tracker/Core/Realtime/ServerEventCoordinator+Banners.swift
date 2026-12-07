import SwiftUI

/// Turns server events into banners, with in-place actions where the user can answer right away.
extension ServerEventCoordinator {
    func banner(for event: ServerEventDto, open: @escaping (AppState.NotificationDestination) -> Void) -> InAppNotifications.Banner? {
        switch event.content {
        case .choreChanged:
            return nil
        case .invitationReceived(let invitation):
            return .init(id: event.eventId, title: "Household invitation",
                         message: "\(invitation.inviterDisplayName) invited you to join \(invitation.householdName).",
                         symbol: "envelope.badge.fill", tint: Theme.Colors.brand, open: { open(.invitations) },
                         actions: [
                            .init(title: "Decline", success: "Invitation declined") {
                                try await self.answer(invitation.invitationId, accept: false)
                            },
                            .init(title: "Accept", symbol: "checkmark", isPrimary: true,
                                  success: "Welcome to \(invitation.householdName)!") {
                                try await self.answer(invitation.invitationId, accept: true)
                            }
                         ])
        case .activity(let kind, let activity):
            return banner(kind, activity, id: event.eventId, open: open)
        }
    }

    private func banner(_ kind: ServerEventDto.Kind, _ activity: ServerEventDto.Activity, id: UUID,
                        open: @escaping (AppState.NotificationDestination) -> Void) -> InAppNotifications.Banner? {
        let actor = activity.actorName ?? String(localized: "Someone")
        let subject = activity.subjectName ?? String(localized: "Someone")
        let chore = activity.choreTitle ?? String(localized: "A chore")
        let household = activity.householdName ?? String(localized: "your household")
        let openChore: (() -> Void)? = activity.choreId.map { choreId in { open(.chore(id: choreId, approval: nil)) } }
        let openHousehold: (() -> Void)? = activity.householdId.map { householdId in { open(.household(householdId)) } }

        switch kind {
        case .choreCompleted:
            return .init(id: id, title: "Chore completed", message: "\(actor) completed \(chore).",
                         symbol: "checkmark.circle.fill", tint: Theme.Colors.success, open: openChore)
        case .approvalRequested:
            var banner = InAppNotifications.Banner(id: id, title: "Approval needed", message: "\(actor) finished \(chore). Take a look?",
                                                   symbol: "person.badge.clock.fill", tint: Theme.Colors.warning)
            if let choreId = activity.choreId, let completionId = activity.completionId {
                let review = { open(.chore(id: choreId, approval: completionId)) }
                banner.open = review
                banner.actions = [
                    .init(title: "Review") { review() },
                    .init(title: "Approve", symbol: "checkmark", isPrimary: true, success: "Approved") {
                        try await self.approve(choreId: choreId, completionId: completionId)
                    }
                ]
            }
            return banner
        case .choreAssigned:
            return .init(id: id, title: "New chore for you", message: "\(actor) assigned you \(chore).",
                         symbol: "person.crop.circle.badge.plus", tint: Theme.Colors.info, open: openChore)
        case .completionApproved:
            return .init(id: id, title: "Completion approved", message: "\(actor) approved \(chore). Nice work!",
                         symbol: "checkmark.seal.fill", tint: Theme.Colors.success, open: openChore)
        case .completionRejected:
            return .init(id: id, title: "Changes requested", message: "\(actor) sent \(chore) back for another try.",
                         symbol: "arrow.uturn.backward.circle.fill", tint: Theme.Colors.danger, open: openChore)
        case .invitationAccepted:
            return .init(id: id, title: "Invitation accepted", message: "\(subject) joined \(household).",
                         symbol: "person.crop.circle.badge.checkmark", tint: Theme.Colors.success, open: openHousehold)
        case .invitationDeclined:
            return .init(id: id, title: "Invitation declined", message: "\(subject) declined your invitation to \(household).",
                         symbol: "person.crop.circle.badge.xmark", tint: Theme.Colors.muted, open: openHousehold)
        case .invitationRevoked:
            return .init(id: id, title: "Invitation withdrawn", message: "Your invitation to \(household) was withdrawn.",
                         symbol: "envelope.badge.shield.half.filled", tint: Theme.Colors.muted)
        case .memberJoined:
            return .init(id: id, title: "New household member", message: "\(actor) joined \(household).",
                         symbol: "person.2.fill", tint: Theme.Colors.info, open: openHousehold)
        case .memberLeft:
            return .init(id: id, title: "Member left", message: "\(subject) left \(household).",
                         symbol: "figure.walk.departure", tint: Theme.Colors.muted, open: openHousehold)
        case .memberRemoved:
            return .init(id: id, title: "Removed from household", message: "\(actor) removed you from \(household).",
                         symbol: "person.crop.circle.badge.minus", tint: Theme.Colors.danger, open: { open(.households) })
        case .roleChanged:
            let role = activity.detail ?? ""
            return .init(id: id, title: "Your role changed", message: "\(actor) made you \(role) in \(household).",
                         symbol: "person.badge.key.fill", tint: Theme.Colors.brand, open: openHousehold)
        case .householdUpdated:
            return nil
        case .householdDeleted:
            return .init(id: id, title: "Household deleted", message: "\(actor) deleted \(household).",
                         symbol: "trash.fill", tint: Theme.Colors.danger, open: { open(.households) })
        }
    }

    private func approve(choreId: UUID, completionId: UUID) async throws {
        let chore = try await chores.get(choreId: choreId)
        guard let pending = chore.pendingCompletion, pending.id == completionId, chore.actions?.canApprove == true else {
            choresChanged(choreId)
            throw InAppNotifications.Unavailable()
        }
        let request = ChoreActionRequest(version: chore.version, occurrenceVersion: chore.occurrence?.version,
                                         completionVersion: pending.version)
        _ = try await chores.perform(choreId: choreId, action: .approve(completionId), request: request, idempotencyKey: UUID())
        choresChanged(choreId)
    }

    private func answer(_ invitationId: UUID, accept: Bool) async throws {
        defer { invitationsChanged() }
        if accept {
            try await invitations.accept(invitationId: invitationId, idempotencyKey: UUID())
            householdsChanged()
        } else {
            try await invitations.decline(invitationId: invitationId, idempotencyKey: UUID())
        }
    }
}
