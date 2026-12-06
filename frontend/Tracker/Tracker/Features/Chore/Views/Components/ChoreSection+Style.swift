import SwiftUI

extension ChoreSection {
    /// Color used for the section's symbol in chore lists.
    var tint: Color {
        switch self {
        case .overdue: Theme.Colors.danger
        case .approval: Theme.Colors.warning
        case .today, .inProgress: Theme.Colors.accent
        case .anytime, .idle, .upcoming: Theme.Colors.muted
        }
    }
}

extension Optional where Wrapped == ChoreSection {
    /// A chore with no active section has nothing left to do, so it reads as done.
    var tint: Color { map(\.tint) ?? Theme.Colors.success }
    var symbol: String { map(\.symbol) ?? "checkmark.circle" }
}
