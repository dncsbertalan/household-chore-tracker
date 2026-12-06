import SwiftUI

/// A household member that can be toggled on or off, shown with a checkmark when selected.
struct SelectableMemberRow: View {
    let member: HouseholdMemberResponse
    let isCurrentUser: Bool
    let isSelected: Bool
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            HStack {
                HouseholdMemberNameView(member: member, isCurrentUser: isCurrentUser)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark").foregroundStyle(.tint)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

extension Set {
    /// Inserts the element when missing, removes it when present.
    mutating func toggle(_ element: Element) {
        if contains(element) { remove(element) } else { insert(element) }
    }
}
