import SwiftUI

/// Derived, display-ready facts about a chore at a point in time. Pure logic, no views.
struct ChoreDetailPresentation {
    let chore: ChoreResponse
    let now: Date

    var latest: ChoreResponse.Completion? {
        chore.completions?.first { $0.choreOccurrenceId == chore.occurrence?.id }
    }
    var rejection: ChoreResponse.Completion? {
        guard latest?.status == "REJECTED", let status = chore.occurrence?.occurrenceStatus,
              status == .pending || status == .inProgress else { return nil }
        return latest
    }
    var section: ChoreSection? { chore.section(at: now) }
    var status: String {
        if rejection != nil { return "Changes requested" }
        if section == .today { return "Due today" }
        if section == .idle { return "Ready to start" }
        return section?.rawValue ?? chore.occurrence?.occurrenceStatus.label ?? "Just once"
    }
    var symbol: String {
        if rejection != nil { return "arrow.uturn.backward.circle" }
        return section?.symbol ?? (chore.occurrence?.occurrenceStatus == .completed ? "checkmark.circle.fill" : "minus.circle")
    }
    var tint: Color {
        if rejection != nil || section == .overdue { return Theme.Colors.danger }
        if section == .approval { return Theme.Colors.warning }
        if section == nil && chore.occurrence?.occurrenceStatus == .completed { return Theme.Colors.success }
        return Theme.Colors.accent
    }
    var icon: String {
        switch chore.schedule?.scheduleType {
        case "FIXED": "calendar"
        case "AFTER_COMPLETION": "arrow.triangle.2.circlepath"
        case "ON_DEMAND": "hand.tap.fill"
        default: "checklist"
        }
    }
    var required: Int { chore.occurrence?.requiredApprovalCount ?? chore.requiredApprovalCount }
    var canEditOccurrence: Bool {
        chore.occurrence == nil || chore.occurrence?.occurrenceStatus == .pending || chore.occurrence?.occurrenceStatus == .inProgress
    }
    func actions(requestedApproval: UUID?) -> [ChoreDetailAction] {
        let grants = chore.actions
        if let requestedApproval, requestedApproval != chore.pendingCompletion?.id { return [] }
        if let pending = chore.pendingCompletion {
            var actions: [ChoreDetailAction] = []
            if grants?.canApprove == true { actions.append(.approve(pending.id)) }
            if grants?.canReject == true { actions.append(.reject(pending.id)) }
            return actions
        }
        if grants?.canCreateOccurrence == true, section == .idle { return [.start] }
        if grants?.canComplete == true, let occurrence = chore.occurrence, canEditOccurrence {
            return [.complete(occurrence.id, again: rejection != nil)]
        }
        return []
    }
}

/// A primary action offered at the bottom of the chore detail screen.
enum ChoreDetailAction: Hashable {
    case start, complete(UUID, again: Bool), approve(UUID), reject(UUID)

    var title: LocalizedStringKey {
        switch self {
        case .start: "Start chore"
        case .complete(_, true): "Submit completion again"
        case .complete: "Mark as completed"
        case .approve: "Approve completion"
        case .reject: "Request changes"
        }
    }

    /// Whether the action can be saved offline and sent later. Approving and requesting changes need the server.
    var worksOffline: Bool {
        switch self {
        case .start, .complete: true
        case .approve, .reject: false
        }
    }

    var mutation: ChoreAction? {
        switch self {
        case .start: nil
        case .complete(let id, _): .complete(id)
        case .approve(let id): .approve(id)
        case .reject(let id): .reject(id)
        }
    }
}

extension ChoreDetailAction {
    var isReject: Bool { if case .reject = self { true } else { false } }
    var isComplete: Bool { if case .complete = self { true } else { false } }
}
