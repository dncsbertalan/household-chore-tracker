import SwiftUI

/// Section header for chore lists: the section's symbol and name, with how many chores it holds.
struct ChoreSectionHeader: View {
    let section: ChoreSection
    let count: Int

    var body: some View {
        HStack(spacing: Theme.Spacing.sm) {
            Label(LocalizedStringKey(section.rawValue), systemImage: section.symbol)
                .foregroundStyle(section == .overdue ? Theme.Colors.danger : .secondary)
            Spacer()
            Text(count, format: .number)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .accessibilityLabel("\(count) chores")
        }
    }
}

extension ChoreSection {
    /// One line explaining what the section means, shown under it. Sections whose name says it all have none.
    var hint: LocalizedStringKey? {
        switch self {
        case .overdue: "These are past their due time. Finish them as soon as you can."
        case .approval: "Someone finished these. An approver needs to review them before they count."
        case .inProgress: "Started, but not finished yet."
        case .anytime: "No deadline. Do them whenever it suits you."
        case .idle: "On-demand chores. Start one when it's needed."
        case .today, .upcoming: nil
        }
    }
}
