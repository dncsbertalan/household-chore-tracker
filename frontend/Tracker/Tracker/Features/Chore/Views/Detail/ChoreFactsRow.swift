import SwiftUI

/// The row of fact cards under the chore header. Stacks vertically at accessibility text sizes.
struct ChoreFactsRow: View {
    let detail: ChoreDetailPresentation
    let lastCompletedAt: Date?
    let completionCount: Int
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Spacing.md))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Theme.Spacing.md))
        let chore = detail.chore
        layout {
            if chore.isOnDemand, detail.section != .idle, let start = chore.occurrence?.createdAt {
                ChoreFactCard(label: "Started", symbol: "play.circle", color: Theme.Colors.info, value: .date(start))
            } else if detail.section != .idle, let due = chore.occurrence?.dueAt {
                ChoreFactCard(label: "Due date", symbol: "calendar", color: detail.tint, value: .date(due))
            }
            if let lastCompletedAt {
                ChoreFactCard(label: "Last completed", symbol: "checkmark.circle", color: Theme.Colors.success, value: .date(lastCompletedAt))
            } else if let schedule = chore.schedule, schedule.scheduleType == "AFTER_COMPLETION", let interval = schedule.intervalDescription {
                ChoreFactCard(label: "Repeat interval", symbol: "repeat", color: Theme.Colors.brand, value: .text(interval))
            } else if chore.schedule == nil, let created = chore.createdAt {
                ChoreFactCard(label: "Created", symbol: "sparkle", color: Theme.Colors.brand, value: .date(created))
            }
            if detail.section == .idle {
                ChoreFactCard(label: "Completions", symbol: "checklist", color: Theme.Colors.brandSecondary, value: .count(completionCount))
            }
        }
        // Lets the cards in a row stretch to the tallest one instead of each keeping its own height.
        .fixedSize(horizontal: false, vertical: true)
    }
}
