import Foundation

nonisolated struct ChoreActionRequest: Codable, Sendable, Equatable {
    let version: Int64
    let occurrenceVersion: Int64?
    let completionVersion: Int64?
    /// When a completion recorded offline actually happened; nil means now.
    var completedAt: Date? = nil
}

nonisolated enum ChoreAction: Sendable {
    case complete(UUID)
    case approve(UUID)
    case reject(UUID)

    var path: String {
        switch self {
        case .complete(let id): "occurrences/\(id)/complete"
        case .approve(let id): "completions/\(id)/approve"
        case .reject(let id): "completions/\(id)/reject"
        }
    }
}
