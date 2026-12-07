import Foundation

/// An editable copy of the assistant's household, with the IDs it will be created under.
nonisolated struct HouseholdDraft: Equatable, Sendable {
    struct Role: Identifiable, Equatable, Sendable {
        var id = UUID()
        var name: String
        var description: String
        var permissions: Set<HouseholdPermission>
        /// The creator's role keeps every permission, so they can always manage what they create.
        var isCreator: Bool
    }

    struct Chore: Identifiable, Equatable, Sendable {
        var id = UUID()
        let scheduleId = UUID()
        let occurrenceId = UUID()
        var title: String
        var description: String
        var schedule: StarterSchedule
    }

    let householdId = UUID()
    let memberId = UUID()
    var name: String
    var description: String
    var roles: [Role]
    var chores: [Chore]
    let explanation: String

    init(name: String, description: String, roles: [Role], chores: [Chore], explanation: String) {
        self.name = name; self.description = description; self.roles = roles; self.chores = chores; self.explanation = explanation
    }

    init(_ suggestion: HouseholdSuggestionResponse) {
        let roles = suggestion.roles.map {
            Role(name: $0.name, description: $0.description, permissions: $0.creator ? Set(HouseholdPermission.allCases) : $0.permissions,
                 isCreator: $0.creator)
        }
        self.init(name: suggestion.name, description: suggestion.description,
                  roles: roles.contains(where: \.isCreator) ? roles : roles.enumerated().map { index, role in
                      var role = role
                      if index == 0 { role.isCreator = true; role.permissions = Set(HouseholdPermission.allCases) }
                      return role
                  },
                  chores: suggestion.chores.map {
                      Chore(title: $0.title, description: $0.description ?? "",
                            schedule: $0.pattern == .afterCompletion ? .every($0.recurrenceInterval, $0.recurrenceUnit ?? .week) : .whenNeeded)
                  },
                  explanation: suggestion.explanation)
    }

    private static func trimmed(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var creatorRole: Role? { roles.first(where: \.isCreator) }

    /// Mirrors the server's limits, so the create button is only enabled for a draft it will accept.
    var isValid: Bool {
        let names = roles.map { Self.trimmed($0.name).lowercased() }
        return !Self.trimmed(name).isEmpty && Self.trimmed(name).utf16.count <= 100 && Self.trimmed(description).utf16.count <= 500
            && creatorRole != nil && names.allSatisfy { !$0.isEmpty && $0.utf16.count <= 50 } && Set(names).count == names.count
            && chores.allSatisfy { !Self.trimmed($0.title).isEmpty && Self.trimmed($0.title).utf16.count <= 100
                && Self.trimmed($0.description).utf16.count <= 500 }
    }

    var householdRequest: CreateHouseholdRequest {
        let description = Self.trimmed(description)
        return CreateHouseholdRequest(
            householdId: householdId, name: Self.trimmed(name), description: description.isEmpty ? nil : description,
            roles: roles.map { CreateHouseholdRoleRequest(householdRoleId: $0.id, name: Self.trimmed($0.name), permissions: $0.permissions) },
            creatorRoleId: creatorRole?.id ?? householdId, householdMemberId: memberId)
    }

    func choreRequest(_ chore: Chore, timeZone: String) -> CreateChoreRequest {
        let description = Self.trimmed(chore.description)
        let unit: ChoreRecurrenceUnit? = if case .every(_, let unit) = chore.schedule { unit } else { nil }
        let interval = if case .every(let interval, _) = chore.schedule { interval } else { 1 }
        return CreateChoreRequest(
            choreId: chore.id, householdId: householdId, title: Self.trimmed(chore.title), description: description.isEmpty ? nil : description,
            pattern: unit == nil ? .onDemand : .afterCompletion, recurrenceUnit: unit, recurrenceInterval: interval,
            scheduledAt: nil, dueAt: nil, timeZoneIdentifier: timeZone, assignedMemberIds: [], requiredApprovalCount: 0,
            choreScheduleId: chore.scheduleId, choreOccurrenceId: unit == nil ? nil : chore.occurrenceId)
    }
}

/// How often a starter chore comes back. Starter chores have no dates, so they repeat after each completion.
nonisolated enum StarterSchedule: Hashable, Sendable {
    case every(Int, ChoreRecurrenceUnit)
    case whenNeeded

    static let presets: [StarterSchedule] = [
        .every(1, .day), .every(2, .day), .every(3, .day), .every(1, .week), .every(2, .week), .every(1, .month), .whenNeeded,
    ]

    var label: String {
        switch self {
        case .whenNeeded: String(localized: "Whenever needed")
        case .every(1, .day): String(localized: "Every day")
        case .every(1, .week): String(localized: "Every week")
        case .every(1, .month): String(localized: "Every month")
        case .every(let interval, let unit):
            ChoreResponse.Schedule(scheduleType: ChoreCreationPattern.fixed.rawValue, recurrenceUnit: unit, recurrenceInterval: interval).summary
        }
    }

    var symbol: String { self == .whenNeeded ? "hand.tap" : "repeat" }
}

/// Keeps one idempotency key per request body: a retry of the same body reuses its key, an edited body gets a new one.
nonisolated struct IdempotencyKeys {
    private var keys: [UUID: (body: any Equatable, key: UUID)] = [:]

    mutating func key<Body: Equatable>(for id: UUID, body: Body) -> UUID {
        if let existing = keys[id], existing.body as? Body == body { return existing.key }
        let key = UUID()
        keys[id] = (body, key)
        return key
    }
}
