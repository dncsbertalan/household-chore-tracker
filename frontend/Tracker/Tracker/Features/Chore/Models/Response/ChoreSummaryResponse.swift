import Foundation

nonisolated struct ChoreSummaryResponse: Codable, Sendable {
    let chore: ChoreResponse
    let recent: [ChoreHistoryEntryResponse]
    let total: Int
}
