import Foundation

nonisolated struct ChoreResponse: Decodable, Identifiable, Sendable {
    let choreId: UUID
    let householdId: UUID
    let title: String
    let description: String?
    var createdAt: Date?
    var assignedMembers: [HouseholdMemberResponse] = []
    var assignedMemberIds: [UUID] = []
    var requiredApprovalCount: Int = 0
    var completions: [Completion]?
    var version: Int64 = 0
    var schedule: Schedule?
    var occurrence: Occurrence?
    var occurrences: [Occurrence]?
    var actions: Actions?

    var id: UUID { choreId }
    var isOnDemand: Bool { schedule?.scheduleType == "ON_DEMAND" }

    struct Schedule: Decodable, Sendable {
        let scheduleType: String
        let recurrenceUnit: ChoreRecurrenceUnit?
        let recurrenceInterval: Int
        var version: Int64 = 0
        var startsAt: Date?
        var timeZoneIdentifier: String = "UTC"
    }
    struct Occurrence: Decodable, Identifiable, Sendable {
        let choreOccurrenceId: UUID
        var title: String?
        var assignedMemberIds: [UUID]?
        var createdAt: Date?
        var requiredApprovalCount: Int?
        let scheduledAt: Date?
        let dueAt: Date?
        let occurrenceStatus: Status
        var version: Int64 = 0
        var id: UUID { choreOccurrenceId }
    }
    enum Status: String, Decodable, Sendable {
        case pending = "PENDING", inProgress = "IN_PROGRESS", awaitingApproval = "AWAITING_APPROVAL"
        case completed = "COMPLETED", skipped = "SKIPPED", cancelled = "CANCELLED"
        var label: String {
            switch self {
            case .pending: "Pending"
            case .inProgress: "In progress"
            case .awaitingApproval: "Awaiting approval"
            case .completed: "Completed"
            case .skipped: "Skipped"
            case .cancelled: "Cancelled"
            }
        }
    }
    struct Completion: Decodable, Identifiable, Sendable {
        let choreCompletionId: UUID
        let choreOccurrenceId: UUID
        var submittedAt: Date?
        var completedByHouseholdMemberId: UUID?
        var requiredApprovalCount: Int?
        var approvals: [Approval]?
        let status: String
        let version: Int64
        var id: UUID { choreCompletionId }
    }
    struct Approval: Decodable, Sendable {
        let reviewedByHouseholdMemberId: UUID
        var reviewedAt: Date?
        let decision: String
    }
    var pendingCompletion: Completion? {
        completions?.first { $0.choreOccurrenceId == occurrence?.id && $0.status == "AWAITING_APPROVAL" }
    }
    struct Actions: Decodable, Sendable {
        let canCreateOccurrence: Bool
        var canComplete = false
        var canApprove = false
        var canReject = false
    }
}

nonisolated struct ChoreHistoryEntry: Decodable, Identifiable, Sendable {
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

extension ChoreResponse.Schedule {
    var intervalDescription: String? {
        guard let recurrenceUnit else { return nil }
        var components = DateComponents()
        let unit: Calendar.Component = switch recurrenceUnit {
        case .hour: .hour
        case .day: .day
        case .week: .weekOfMonth
        case .month: .month
        case .year: .year
        }
        components.setValue(recurrenceInterval, for: unit)
        let formatter = DateComponentsFormatter()
        formatter.unitsStyle = .full
        return formatter.string(from: components)
    }

    var summary: String {
        guard let interval = intervalDescription else { return String(localized: "Whenever needed") }
        if scheduleType == "AFTER_COMPLETION" { return String(localized: "Every \(interval) after completion") }
        if recurrenceUnit == .week, recurrenceInterval == 1, let startsAt {
            let zone = TimeZone(identifier: timeZoneIdentifier) ?? .autoupdatingCurrent
            let weekday = startsAt.formatted(Date.FormatStyle(timeZone: zone).weekday(.wide))
            return String(localized: "Every \(weekday)")
        }
        return String(localized: "Every \(interval)")
    }
}

nonisolated struct ChoreDetailSummary: Decodable, Sendable {
    let chore: ChoreResponse
    let recent: [ChoreHistoryEntry]
    let total: Int
}
