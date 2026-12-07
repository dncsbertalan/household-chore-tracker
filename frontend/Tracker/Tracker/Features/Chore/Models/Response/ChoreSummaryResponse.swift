import Foundation

nonisolated struct ChoreSummaryResponse: Decodable, Sendable {
    let chore: ChoreResponse
    let recent: [ChoreHistoryEntryResponse]
    let total: Int
}
