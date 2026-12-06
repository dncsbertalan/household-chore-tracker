import SwiftUI

/// The "More" menu in the chore detail toolbar. Only shows the entries the user is allowed to use.
struct ChoreDetailMenu: View {
    let canEdit: Bool
    let canAssign: Bool
    let hasHistory: Bool
    let canDelete: Bool
    let onEdit: () -> Void
    let onAssign: () -> Void
    let onShowHistory: () -> Void
    let onDelete: () -> Void

    /// Whether the menu would contain anything at all.
    var hasEntries: Bool { canEdit || canAssign || hasHistory || canDelete }

    var body: some View {
        Menu {
            if canEdit { Button("Edit chore", systemImage: "pencil", action: onEdit) }
            if canAssign { Button("Change assigned members", systemImage: "person.2", action: onAssign) }
            if hasHistory { Button("Completion history", systemImage: "clock", action: onShowHistory) }
            if canDelete { Button("Delete chore", systemImage: "trash", role: .destructive, action: onDelete) }
        } label: {
            Label("More", systemImage: "ellipsis.circle")
        }
    }
}
