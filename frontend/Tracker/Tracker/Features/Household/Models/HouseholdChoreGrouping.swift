import Foundation

/// Which chores a household chore list shows. The same choice applies to both tabs where it makes sense:
/// on the Done tab "assigned to me" means "done by me", and a member means who did it.
enum HouseholdChoreFilter: Hashable {
    case all, assignedToMe, unassigned, awaitingApproval
    case member(UUID)

    /// Filters that only make sense for chores still to do.
    var isActiveOnly: Bool { self == .unassigned || self == .awaitingApproval }
}

/// How the Done tab groups finished chores.
enum HouseholdDoneGrouping: String, CaseIterable, Identifiable {
    case date = "Date", type = "Chore type", member = "Member"
    var id: Self { self }

    var symbol: String {
        switch self {
        case .date: "calendar"
        case .type: "square.grid.2x2"
        case .member: "person.2"
        }
    }
}

/// A titled group of finished chores on the Done tab.
struct HouseholdDoneGroup: Identifiable {
    let id: String
    let title: String
    let items: [ChoreHistoryEntryResponse]
}

/// Pure grouping and filtering for a household's chore lists, kept apart from the views so it can be tested.
enum HouseholdChoreGrouping {
    /// The members a chore currently belongs to: the active occurrence's assignees, or the chore's defaults when idle.
    static func assignees(of chore: ChoreResponse, section: ChoreSection?) -> [UUID] {
        if section == .idle || section == nil { return chore.assignedMemberIds }
        return chore.occurrence?.assignedMemberIds ?? chore.assignedMemberIds
    }

    static func matches(_ chore: ChoreResponse, section: ChoreSection, filter: HouseholdChoreFilter, me: UUID?) -> Bool {
        let ids = assignees(of: chore, section: section)
        switch filter {
        case .all: return true
        case .assignedToMe: return me.map(ids.contains) ?? false
        case .unassigned: return ids.isEmpty
        case .awaitingApproval: return section == .approval
        case .member(let id): return ids.contains(id)
        }
    }

    /// Chores still to do, grouped like the Chores tab and ordered by urgency. Finished one-time chores are left out:
    /// they belong to the Done tab.
    static func activeSections(_ chores: [ChoreResponse], filter: HouseholdChoreFilter = .all, me: UUID? = nil,
                               now: Date = .now) -> [(section: ChoreSection, items: [ChoreResponse])] {
        var buckets: [ChoreSection: [ChoreResponse]] = [:]
        for chore in chores {
            guard let section = chore.section(at: now), matches(chore, section: section, filter: filter, me: me) else { continue }
            buckets[section, default: []].append(chore)
        }
        return ChoreSection.allCases.compactMap { section in
            guard let items = buckets[section] else { return nil }
            return (section, items.sorted(by: urgency))
        }
    }

    /// The first `limit` chores across the sections, keeping the grouping. Used where only a preview fits.
    static func prefix(_ sections: [(section: ChoreSection, items: [ChoreResponse])], limit: Int)
        -> [(section: ChoreSection, items: [ChoreResponse])] {
        var remaining = limit
        return sections.compactMap { group in
            guard remaining > 0 else { return nil }
            let items = Array(group.items.prefix(remaining))
            remaining -= items.count
            return (group.section, items)
        }
    }

    static func matches(_ entry: ChoreHistoryEntryResponse, filter: HouseholdChoreFilter, me: UUID?) -> Bool {
        switch filter {
        case .all: true
        case .assignedToMe: entry.memberId == me
        case .member(let id): entry.memberId == id
        case .unassigned, .awaitingApproval: false
        }
    }

    /// Finished chores grouped by when they were done, which member did them, or what kind of chore they are.
    static func doneGroups(_ entries: [ChoreHistoryEntryResponse], by grouping: HouseholdDoneGrouping,
                           chores: [ChoreResponse], now: Date = .now,
                           calendar: Calendar = .autoupdatingCurrent) -> [HouseholdDoneGroup] {
        let sorted = entries.sorted { $0.submittedAt > $1.submittedAt }
        switch grouping {
        case .date:
            return ordered(sorted) { dateKey(for: $0.submittedAt, now: now, calendar: calendar) }
        case .member:
            return ordered(sorted) { (id: $0.memberId.uuidString, title: $0.memberName) }
                .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        case .type:
            let kinds = Dictionary(chores.map { ($0.id, ChoreKind(chore: $0)) }, uniquingKeysWith: { first, _ in first })
            let groups = ordered(sorted) { entry in
                let kind = kinds[entry.choreId] ?? .removed
                return (id: kind.rawValue, title: String(localized: String.LocalizationValue(kind.rawValue)))
            }
            return groups.sorted {
                (ChoreKind(rawValue: $0.id)?.order ?? .max) < (ChoreKind(rawValue: $1.id)?.order ?? .max)
            }
        }
    }

    /// Kinds of chore, by how they come back.
    enum ChoreKind: String {
        case repeating = "Repeating", once = "One-time", onDemand = "On demand", removed = "Removed chores"
        var order: Int { [.repeating, .once, .onDemand, .removed].firstIndex(of: self) ?? 0 }

        init(chore: ChoreResponse) {
            switch chore.schedule?.scheduleType {
            case "FIXED", "AFTER_COMPLETION": self = .repeating
            case "ON_DEMAND": self = .onDemand
            default: self = .once
            }
        }
    }

    // MARK: Helpers

    /// Groups entries in the order their keys first appear.
    private static func ordered(_ entries: [ChoreHistoryEntryResponse],
                                key: (ChoreHistoryEntryResponse) -> (id: String, title: String)) -> [HouseholdDoneGroup] {
        var order: [String] = []
        var titles: [String: String] = [:]
        var items: [String: [ChoreHistoryEntryResponse]] = [:]
        for entry in entries {
            let (id, title) = key(entry)
            if items[id] == nil { order.append(id); titles[id] = title }
            items[id, default: []].append(entry)
        }
        return order.map { HouseholdDoneGroup(id: $0, title: titles[$0] ?? $0, items: items[$0] ?? []) }
    }

    /// Today, Yesterday, This week, then one group per month.
    static func dateKey(for date: Date, now: Date, calendar: Calendar) -> (id: String, title: String) {
        if calendar.isDate(date, inSameDayAs: now) { return ("today", String(localized: "Today")) }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) {
            return ("yesterday", String(localized: "Yesterday"))
        }
        if calendar.isDate(date, equalTo: now, toGranularity: .weekOfYear) { return ("week", String(localized: "This week")) }
        let month = calendar.dateComponents([.year, .month], from: date)
        let title = date.formatted(.dateTime.month(.wide).year())
        return ("\(month.year ?? 0)-\(month.month ?? 0)", title)
    }

    private static func urgency(_ lhs: ChoreResponse, _ rhs: ChoreResponse) -> Bool {
        let left = lhs.occurrence?.dueAt ?? lhs.occurrence?.scheduledAt ?? .distantFuture
        let right = rhs.occurrence?.dueAt ?? rhs.occurrence?.scheduledAt ?? .distantFuture
        if left != right { return left < right }
        let order = lhs.title.localizedStandardCompare(rhs.title)
        return order == .orderedSame ? lhs.id.uuidString < rhs.id.uuidString : order == .orderedAscending
    }
}
