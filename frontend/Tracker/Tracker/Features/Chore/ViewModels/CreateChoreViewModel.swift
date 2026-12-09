import Foundation
import Observation

@Observable
@MainActor
final class CreateChoreViewModel {
    let household: HouseholdResponse
    var title = ""
    var description = ""
    var pattern: ChoreCreationPattern = .once
    var recurrenceUnit: ChoreRecurrenceUnit = .week
    var recurrenceInterval = 1
    var hasScheduledDate = false
    var scheduledAt = Date()
    var hasDueDate = false
    var dueAt = Date().addingTimeInterval(3600)
    var assignedMemberIds: Set<UUID> = []
    var requiredApprovalCount = 0
    private(set) var isCreating = false
    private(set) var creationSucceeded = false
    var errorMessage: String?

    @ObservationIgnored private let repository: any ChoreRepositoryProtocol
    /// Saves a new chore while offline; nil where offline changes aren't supported, such as previews.
    @ObservationIgnored private let offline: OfflineChoreActions?
    /// Set when the chore was saved on the device to be sent once the connection is back.
    private(set) var savedOffline = false
    @ObservationIgnored private let choreId = UUID()
    @ObservationIgnored private let scheduleId = UUID()
    @ObservationIgnored private let occurrenceId = UUID()
    @ObservationIgnored private var lastRequest: CreateChoreRequest?
    @ObservationIgnored private var idempotencyKey = UUID()
    let editing: ChoreResponse?
    /// New chores can be saved offline and sent later; edits need the server.
    var worksOffline: Bool { editing == nil && offline != nil }
    var timeZoneIdentifier: String { editing?.schedule?.timeZoneIdentifier ?? TimeZone.current.identifier }
    var canAssign: Bool { household.me.householdRole.permissions.contains(.choreAssignMember) || editing == nil }

    var maxApprovals: Int {
        let eligible = household.members.filter { $0.householdRole.permissions.contains(.choreApproveCompletion) }
        let submitters = household.members.filter {
            $0.householdRole.permissions.contains(.choreComplete) && (assignedMemberIds.isEmpty || assignedMemberIds.contains($0.id))
        }
        guard !submitters.isEmpty else { return 0 }
        let mustExcludeSelf = submitters.contains { member in
            eligible.contains(where: { $0.id == member.id }) && !member.householdRole.permissions.contains(.choreSelfApproveCompletion)
        }
        return eligible.count - (mustExcludeSelf ? 1 : 0)
    }

    init(household: HouseholdResponse, repository: any ChoreRepositoryProtocol, suggestion: ChoreSuggestionResponse? = nil,
         editing: ChoreResponse? = nil, offline: OfflineChoreActions? = nil) {
        self.editing = editing
        self.household = household
        self.repository = repository
        self.offline = offline
        if let editing {
            title = editing.title
            description = editing.description ?? ""
            pattern = ChoreCreationPattern(rawValue: editing.schedule?.scheduleType ?? "ONCE") ?? .once
            recurrenceUnit = editing.schedule?.recurrenceUnit ?? .week
            recurrenceInterval = editing.schedule?.recurrenceInterval ?? 1
            hasScheduledDate = editing.occurrence?.scheduledAt != nil
            scheduledAt = editing.occurrence?.scheduledAt ?? editing.schedule?.startsAt ?? .now
            hasDueDate = editing.occurrence?.dueAt != nil
            dueAt = editing.occurrence?.dueAt ?? .now
            assignedMemberIds = Set(editing.assignedMemberIds)
            requiredApprovalCount = editing.requiredApprovalCount
        } else if let suggestion {
            title = suggestion.title
            description = suggestion.description ?? ""
            pattern = suggestion.pattern
            recurrenceUnit = suggestion.recurrenceUnit ?? .week
            recurrenceInterval = suggestion.recurrenceInterval
            hasScheduledDate = suggestion.scheduledAt != nil
            scheduledAt = suggestion.scheduledAt ?? Date()
            hasDueDate = suggestion.dueAt != nil
            dueAt = suggestion.dueAt ?? Date()
            assignedMemberIds = Set(suggestion.assignedMemberIds)
            requiredApprovalCount = suggestion.requiredApprovalCount
        }
    }

    var request: CreateChoreRequest {
        let description = description.trimmingCharacters(in: .whitespacesAndNewlines)
        return CreateChoreRequest(choreId: choreId, householdId: household.id,
            title: title.trimmingCharacters(in: .whitespacesAndNewlines), description: description.isEmpty ? nil : description,
            pattern: pattern, recurrenceUnit: pattern.isRecurring ? recurrenceUnit : nil,
            recurrenceInterval: pattern.isRecurring ? recurrenceInterval : 1,
            scheduledAt: pattern != .onDemand && (hasScheduledDate || pattern == .fixed) ? scheduledAt : nil,
            dueAt: pattern != .onDemand && hasDueDate ? dueAt : nil, timeZoneIdentifier: timeZoneIdentifier,
            assignedMemberIds: assignedMemberIds.sorted { $0.uuidString < $1.uuidString }, requiredApprovalCount: requiredApprovalCount,
            choreScheduleId: pattern == .once ? nil : scheduleId,
            choreOccurrenceId: pattern == .onDemand ? nil : occurrenceId)
    }

    var canCreate: Bool {
        let request = request
        return household.me.householdRole.permissions.contains(editing == nil ? .choreCreate : .choreUpdate) && !isCreating && !creationSucceeded
            && !request.title.isEmpty && request.title.utf16.count <= 100
            && (request.description?.utf16.count ?? 0) <= 500 && request.recurrenceInterval >= 1
            && requiredApprovalCount >= 0 && requiredApprovalCount <= maxApprovals
            && assignedMemberIds.isSubset(of: Set(household.members.map(\.id)))
            && (request.scheduledAt == nil || request.dueAt == nil || request.dueAt! >= request.scheduledAt!)
    }

    func create() async {
        guard canCreate else { return }
        let request = request
        if lastRequest != request { lastRequest = request; idempotencyKey = UUID() }
        isCreating = true
        errorMessage = nil
        defer { isCreating = false }

        // A new chore can be made offline; edits need the server.
        if let offline, offline.isOffline {
            guard editing == nil else { return }
            await offline.create(request, in: household)
            savedOffline = true
            creationSucceeded = true
            return
        }

        do {
            if let editing {
                let update = UpdateChoreRequest(chore: editing, form: request)
                _ = try await repository.update(choreId: editing.id, request: update, idempotencyKey: idempotencyKey)
            } else {
                try await repository.create(request, idempotencyKey: idempotencyKey)
            }
            creationSucceeded = true
        } catch is CancellationError {
        } catch {
            guard !Task.isCancelled else { return }
            errorMessage = error.localizedDescription
        }
    }
}
