import Foundation

nonisolated struct ServerEvent: Decodable, Sendable {
    let eventId: UUID
    let timestamp: Date
    let content: Content

    enum Content: Sendable {
        case choreChanged(UUID)
        case invitationReceived(Invitation)
        case choreCompleted(ChoreCompletion)
        case approvalRequested(ChoreCompletion)
    }

    struct ChoreCompletion: Decodable, Sendable {
        let choreId: UUID
        let completionId: UUID
        let choreTitle: String
    }

    struct Invitation: Decodable, Sendable {
        let invitationId: UUID
        let householdId: UUID
        let householdName: String
        let inviterId: UUID
        let inviterDisplayName: String
    }

    private enum Kind: String, Decodable {
        case choreChanged = "CHORE_CHANGED"
        case choreCompleted = "CHORE_COMPLETED"
        case approvalRequested = "CHORE_APPROVAL_REQUESTED"
        case invitationReceived = "HOUSEHOLD_INVITATION_RECEIVED"
    }
    private enum CodingKeys: CodingKey { case eventId, timestamp, type, payload }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        eventId = try fields.decode(UUID.self, forKey: .eventId)
        timestamp = try Date.ISO8601FormatStyle().parse(fields.decode(String.self, forKey: .timestamp))
        switch try fields.decode(Kind.self, forKey: .type) {
        case .choreChanged:
            content = .choreChanged(try fields.decode(UUID.self, forKey: .payload))
        case .choreCompleted:
            content = .choreCompleted(try fields.decode(ChoreCompletion.self, forKey: .payload))
        case .approvalRequested:
            content = .approvalRequested(try fields.decode(ChoreCompletion.self, forKey: .payload))
        case .invitationReceived:
            content = .invitationReceived(try fields.decode(Invitation.self, forKey: .payload))
        }
    }
}
