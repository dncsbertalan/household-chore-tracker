import Foundation

nonisolated struct RealtimeEvent: Decodable, Sendable {
    let eventId: UUID
    let timestamp: Date
    let content: Content

    enum Content: Sendable {
        case invitationReceived(Invitation)
    }

    struct Invitation: Decodable, Sendable {
        let invitationId: UUID
        let householdId: UUID
        let householdName: String
        let inviterId: UUID
        let inviterDisplayName: String
    }

    private enum Kind: String, Decodable {
        case invitationReceived = "HOUSEHOLD_INVITATION_RECEIVED"
    }
    private enum CodingKeys: CodingKey { case eventId, timestamp, type, payload }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        eventId = try fields.decode(UUID.self, forKey: .eventId)
        timestamp = try Date.ISO8601FormatStyle().parse(fields.decode(String.self, forKey: .timestamp))
        switch try fields.decode(Kind.self, forKey: .type) {
        case .invitationReceived:
            content = .invitationReceived(try fields.decode(Invitation.self, forKey: .payload))
        }
    }
}
