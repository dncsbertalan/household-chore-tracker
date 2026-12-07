import Foundation

nonisolated struct ChoreHistoryEntryResponse: Decodable, Identifiable, Sendable {
    let choreId: UUID
    let completionId: UUID
    let memberName: String
    let householdId: UUID
    let memberId: UUID
    let title: String
    let submittedAt: Date
    var dueAt: Date?
    var id: UUID { completionId }
}
