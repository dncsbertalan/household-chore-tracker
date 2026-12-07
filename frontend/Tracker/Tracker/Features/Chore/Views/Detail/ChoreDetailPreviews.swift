#if DEBUG
import SwiftUI

private enum DetailExample: String, CaseIterable {
    case today, overdue, upcoming, once, idle, active, interval, submitted, reviewer, approved, rejected, completed, loading, error

    var repository: PreviewChoreRepository {
        let home = PreviewHouseholdRepository.mockedData[0]
        let me = home.members[0]
        let other = PreviewHouseholdRepository.mockedData[1].members[0]
        let now = Date()
        let id = UUID()
        let occurrenceId = UUID()
        let pattern: String? = switch self {
        case .idle, .active: "ON_DEMAND"
        case .interval: "AFTER_COMPLETION"
        case .once, .completed: nil
        default: "FIXED"
        }
        let pending = self == .submitted || self == .reviewer || self == .approved
        let date = switch self {
        case .today: Calendar.current.startOfDay(for: now).addingTimeInterval(86399)
        case .overdue: now.addingTimeInterval(-86400)
        default: now.addingTimeInterval(172800)
        }
        let person = self == .upcoming ? other : me
        let assigned = self == .once || self == .idle ? [] : [person]
        var chore = ChoreResponse(choreId: id, householdId: home.id, title: "Water the kitchen herbs",
            description: "Check the soil in the basil and rosemary pots before watering.", createdAt: now.addingTimeInterval(-604800),
            assignedMembers: assigned, assignedMemberIds: assigned.map(\.id), requiredApprovalCount: pending ? 2 : 0)
        chore.schedule = pattern.map { .init(scheduleType: $0, recurrenceUnit: $0 == "ON_DEMAND" ? nil : .week,
                                             recurrenceInterval: 1, startsAt: date) }
        if self != .idle {
            chore.occurrence = .init(choreOccurrenceId: occurrenceId, createdAt: now.addingTimeInterval(-7200),
                scheduledAt: pattern == "ON_DEMAND" ? nil : date, dueAt: pattern == "ON_DEMAND" ? nil : date,
                occurrenceStatus: pending ? .awaitingApproval : self == .completed ? .completed : .pending)
        }
        if pending || self == .rejected {
            let votes: [ChoreResponse.Approval] = switch self {
            case .approved: [.init(reviewedByHouseholdMemberId: me.id, reviewedAt: now, decision: "APPROVED")]
            case .rejected: [.init(reviewedByHouseholdMemberId: me.id, reviewedAt: now, decision: "REJECTED")]
            default: []
            }
            chore.completions = [.init(choreCompletionId: UUID(), choreOccurrenceId: occurrenceId,
                submittedAt: now.addingTimeInterval(-1800), completedByHouseholdMemberId: self == .submitted ? me.id : other.id,
                requiredApprovalCount: 2, approvals: votes, status: pending ? "AWAITING_APPROVAL" : "REJECTED", version: 1)]
        }
        chore.actions = .init(canCreateOccurrence: self == .idle,
            canComplete: !pending && self != .completed && self != .idle && self != .upcoming,
            canApprove: self == .reviewer, canReject: self == .reviewer)
        let entry = ChoreHistoryEntryResponse(choreId: id, completionId: UUID(), memberName: me.firstName, householdId: home.id,
            memberId: me.id, title: chore.title, submittedAt: now.addingTimeInterval(-604800))
        return PreviewChoreRepository(detailFixture: .init(chore: chore, recent: [entry], total: 1),
            detailLoadError: self == .error ? .noInternet : nil, detailLoadDelay: self == .loading ? .seconds(3600) : nil)
    }
}

private struct DetailPreviewGallery: View {
    @State var example: DetailExample
    @State private var state = AppState()

    var body: some View {
        NavigationStack {
            ChoreDetailView(viewModel: .init(choreId: UUID(), repository: example.repository, householdRepository: PreviewHouseholdRepository()))
                .id(example)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Menu(example.rawValue) {
                            ForEach(DetailExample.allCases, id: \.self) { item in Button(item.rawValue) { example = item } }
                        }
                    }
                }
        }
        .environment(state).environment(\.container, DependencyContainer.mock())
        .onAppear { state.isOnline = true }
    }
}

#Preview("Detail states") { DetailPreviewGallery(example: .today) }
#Preview("Review · Dark") { DetailPreviewGallery(example: .reviewer).preferredColorScheme(.dark) }
#Preview("Changes requested · Large type") { DetailPreviewGallery(example: .rejected).dynamicTypeSize(.accessibility2) }
#endif
