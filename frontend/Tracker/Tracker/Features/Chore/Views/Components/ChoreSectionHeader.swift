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
        case .approval: "Someone finished these. An approver needs to review them before they count."
        case .idle: "On-demand chores. Start one when it's needed."
        case .overdue, .inProgress, .anytime, .today, .upcoming: nil
        }
    }
}
