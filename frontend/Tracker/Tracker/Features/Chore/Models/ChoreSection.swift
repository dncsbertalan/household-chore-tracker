import Foundation

/// Urgency groups the chore lists use, derived from a chore's current occurrence.
enum ChoreSection: String, CaseIterable, Identifiable {
    case overdue = "Overdue", today = "Today", inProgress = "In progress"
    case approval = "Awaiting approval", anytime = "Anytime", idle = "Whenever needed", upcoming = "Upcoming"
    var id: Self { self }

    var symbol: String {
        switch self {
        case .overdue: "exclamationmark.circle"
        case .today: "sun.max"
        case .inProgress: "play.circle"
        case .approval: "person.badge.clock"
        case .anytime: "checklist"
        case .idle: "hand.tap"
        case .upcoming: "calendar"
        }
    }
}

extension ChoreResponse {
    func section(at now: Date, calendar: Calendar = .autoupdatingCurrent) -> ChoreSection? {
        switch occurrence?.occurrenceStatus {
        case .completed, .skipped, .cancelled, nil: return isOnDemand ? .idle : nil
        case .awaitingApproval: return .approval
        case .inProgress: return .inProgress
        case .pending:
            if isOnDemand { return .inProgress }
            guard let due = occurrence?.dueAt else {
                if let scheduled = occurrence?.scheduledAt, scheduled > now { return .upcoming }
                return .anytime
            }
            if due < now { return .overdue }
            return calendar.isDate(due, inSameDayAs: now) ? .today : .upcoming
        }
    }
}
