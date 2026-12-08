import XCTest
@testable import Tracker

final class HouseholdChoreGroupingTests: XCTestCase {
    private let me = UUID()
    private let other = UUID()
    private let now = Date(timeIntervalSince1970: 1_796_000_000) // a Wednesday midday, UTC
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.firstWeekday = 2
        return calendar
    }

    private func chore(_ title: String, status: ChoreResponse.Status?, due: Date? = nil, assignees: [UUID] = [],
                       pattern: String? = "FIXED") -> ChoreResponse {
        var chore = ChoreResponse(choreId: UUID(), householdId: UUID(), title: title, description: nil,
                                  assignedMemberIds: assignees)
        chore.schedule = pattern.map { .init(scheduleType: $0, recurrenceUnit: nil, recurrenceInterval: 1) }
        chore.occurrence = status.map { .init(choreOccurrenceId: UUID(), assignedMemberIds: assignees, scheduledAt: nil,
                                              dueAt: due, occurrenceStatus: $0) }
        return chore
    }

    private func entry(_ title: String, by member: UUID, name: String, at date: Date, chore: UUID = UUID()) -> ChoreHistoryEntryResponse {
        ChoreHistoryEntryResponse(choreId: chore, completionId: UUID(), memberName: name, householdId: UUID(),
                                  memberId: member, title: title, submittedAt: date)
    }

    func testActiveSectionsFollowTheChoresTabOrderAndLeaveFinishedChoresOut() {
        let chores = [
            chore("Later", status: .pending, due: now.addingTimeInterval(5 * 86_400), assignees: [me]),
            chore("Late", status: .pending, due: now.addingTimeInterval(-3_600), assignees: [other]),
            chore("Review", status: .awaitingApproval, assignees: [other]),
            chore("Done once", status: .completed, pattern: nil),
            chore("Whenever", status: nil, pattern: "ON_DEMAND"),
        ]
        let sections = HouseholdChoreGrouping.activeSections(chores, now: now)
        XCTAssertEqual(sections.map(\.section), [.overdue, .approval, .idle, .upcoming])
        XCTAssertFalse(sections.flatMap(\.items).contains { $0.title == "Done once" })

        let mine = HouseholdChoreGrouping.activeSections(chores, filter: .assignedToMe, me: me, now: now)
        XCTAssertEqual(mine.flatMap(\.items).map(\.title), ["Later"])
        let unassigned = HouseholdChoreGrouping.activeSections(chores, filter: .unassigned, me: me, now: now)
        XCTAssertEqual(unassigned.flatMap(\.items).map(\.title), ["Whenever"])
        let approval = HouseholdChoreGrouping.activeSections(chores, filter: .awaitingApproval, me: me, now: now)
        XCTAssertEqual(approval.map(\.section), [.approval])
        let theirs = HouseholdChoreGrouping.activeSections(chores, filter: .member(other), me: me, now: now)
        XCTAssertEqual(theirs.flatMap(\.items).map(\.title), ["Late", "Review"])
    }

    func testPrefixKeepsTheGroupingButCapsTheTotal() {
        var chores: [ChoreResponse] = []
        for index in 0..<4 {
            let hours = Double(index + 1) * 3_600
            let days = Double(index + 2) * 86_400
            chores.append(chore("Late \(index)", status: .pending, due: now.addingTimeInterval(-hours)))
            chores.append(chore("Soon \(index)", status: .pending, due: now.addingTimeInterval(days)))
        }
        let shown = HouseholdChoreGrouping.prefix(HouseholdChoreGrouping.activeSections(chores, now: now), limit: 5)
        XCTAssertEqual(shown.map(\.section), [.overdue, .upcoming])
        XCTAssertEqual(shown.map(\.items.count), [4, 1])
        XCTAssertEqual(shown[0].items.first?.title, "Late 3", "most overdue first")
    }

    func testDoneGroupsByDateTypeAndMember() {
        let repeating = chore("Dishes", status: .pending)
        let once = chore("Fix the shelf", status: .completed, pattern: nil)
        let entries = [
            entry("Dishes", by: me, name: "Anna", at: now.addingTimeInterval(-600), chore: repeating.id),
            entry("Fix the shelf", by: other, name: "Bence", at: now.addingTimeInterval(-86_400), chore: once.id),
            entry("Old chore", by: other, name: "Bence", at: now.addingTimeInterval(-40 * 86_400)),
        ]
        let byDate = HouseholdChoreGrouping.doneGroups(entries, by: .date, chores: [repeating, once], now: now, calendar: calendar)
        XCTAssertEqual(byDate.map(\.id).prefix(2), ["today", "yesterday"])
        XCTAssertEqual(byDate.count, 3)

        let byType = HouseholdChoreGrouping.doneGroups(entries, by: .type, chores: [repeating, once], now: now, calendar: calendar)
        XCTAssertEqual(byType.map(\.id), ["Repeating", "One-time", "Removed chores"])

        let byMember = HouseholdChoreGrouping.doneGroups(entries, by: .member, chores: [], now: now, calendar: calendar)
        XCTAssertEqual(byMember.map(\.title), ["Anna", "Bence"])
        XCTAssertEqual(byMember.last?.items.map(\.title), ["Fix the shelf", "Old chore"], "newest first within a group")

        XCTAssertEqual(entries.filter { HouseholdChoreGrouping.matches($0, filter: .assignedToMe, me: me) }.count, 1)
        XCTAssertTrue(entries.allSatisfy { !HouseholdChoreGrouping.matches($0, filter: .awaitingApproval, me: me) })
    }
}
