import Foundation

nonisolated struct ServerEventDto: Decodable, Sendable {
    let eventId: UUID
    let timestamp: Date
    let content: Content

    enum Content: Sendable {
        case choreChanged(UUID)
        case invitationReceived(Invitation)
        case activity(Kind, Activity)
    }

    /// Person-facing events that share the `Activity` payload.
    enum Kind: String, Decodable, Sendable {
        case choreCompleted = "CHORE_COMPLETED"
        case approvalRequested = "CHORE_APPROVAL_REQUESTED"
        case choreAssigned = "CHORE_ASSIGNED"
        case completionApproved = "CHORE_COMPLETION_APPROVED"
        case completionRejected = "CHORE_COMPLETION_REJECTED"
        case invitationAccepted = "HOUSEHOLD_INVITATION_ACCEPTED"
        case invitationDeclined = "HOUSEHOLD_INVITATION_DECLINED"
        case invitationRevoked = "HOUSEHOLD_INVITATION_REVOKED"
        case memberJoined = "HOUSEHOLD_MEMBER_JOINED"
        case memberLeft = "HOUSEHOLD_MEMBER_LEFT"
        case memberRemoved = "HOUSEHOLD_MEMBER_REMOVED"
        case roleChanged = "HOUSEHOLD_ROLE_CHANGED"
        /// Name or description changed: a silent refresh, no banner.
        case householdUpdated = "HOUSEHOLD_UPDATED"
        case householdDeleted = "HOUSEHOLD_DELETED"

        var isChore: Bool { rawValue.hasPrefix("CHORE_") }
    }

    /// Every field is optional: each kind fills only what it needs.
    struct Activity: Decodable, Sendable {
        var householdId: UUID?
        var householdName: String?
        var choreId: UUID?
        var completionId: UUID?
        var choreTitle: String?
        var invitationId: UUID?
        var actorName: String?
        var subjectName: String?
        var detail: String?
    }

    struct Invitation: Decodable, Sendable {
        let invitationId: UUID
        let householdId: UUID
        let householdName: String
        let inviterId: UUID
        let inviterDisplayName: String
    }

    private enum CodingKeys: CodingKey { case eventId, timestamp, type, payload }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        eventId = try fields.decode(UUID.self, forKey: .eventId)
        timestamp = try Date.ISO8601FormatStyle().parse(fields.decode(String.self, forKey: .timestamp))
        switch try fields.decode(String.self, forKey: .type) {
        case "CHORE_CHANGED":
            content = .choreChanged(try fields.decode(UUID.self, forKey: .payload))
        case "HOUSEHOLD_INVITATION_RECEIVED":
            content = .invitationReceived(try fields.decode(Invitation.self, forKey: .payload))
        case let type:
            guard let kind = Kind(rawValue: type) else {
                throw DecodingError.dataCorruptedError(forKey: .type, in: fields, debugDescription: "Unknown event \(type)")
            }
            content = .activity(kind, try fields.decode(Activity.self, forKey: .payload))
        }
    }
}
