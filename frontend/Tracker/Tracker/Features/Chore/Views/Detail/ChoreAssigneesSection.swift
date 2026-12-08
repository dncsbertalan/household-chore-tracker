import SwiftUI

/// Lists who a chore is assigned to. Tapping a member either opens the assignee picker
/// (when the user may reassign) or the member's profile.
struct ChoreAssigneesSection: View {
    let memberIds: [UUID]
    let household: HouseholdResponse?
    /// Members embedded in the chore, used when the household hasn't loaded or no longer contains them.
    let choreMembers: [HouseholdMemberResponse]
    let canAssign: Bool
    let onChangeAssignees: () -> Void
    @Environment(\.container) private var container

    var body: some View {
        TitledSection("Assigned members") {
            if memberIds.isEmpty { anyoneRow }
            ForEach(memberIds, id: \.self) { id in row(for: id) }
        }
    }

    private var anyoneRow: some View {
        HStack(spacing: Theme.Spacing.md) {
            Image(systemName: "person.2")
                .frame(width: Theme.AvatarSize.medium, height: Theme.AvatarSize.medium)
                .background(.quaternary, in: Circle())
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text("Anyone").font(.headline)
                Text("Eligible household members can complete this chore.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private func row(for id: UUID) -> some View {
        let isMe = id == household?.me.id
        let person = ChorePersonRow(member: member(id), isMe: isMe,
                                    caption: isMe ? String(localized: "Assigned to you") : String(localized: "Assigned member"))
        if canAssign {
            Button(action: onChangeAssignees) { DisclosureRow { person } }
                .buttonStyle(.plain)
        } else if let householdMember = household?.members.first(where: { $0.id == id }) {
            NavigationLink {
                HouseholdMemberDetailView(member: householdMember, isCurrentUser: isMe, store: container.store, repository: container.householdRepository)
            } label: { DisclosureRow { person } }
            .buttonStyle(.plain)
        } else {
            person
        }
    }

    private func member(_ id: UUID) -> HouseholdMemberResponse? {
        household?.members.first { $0.id == id } ?? choreMembers.first { $0.id == id }
    }
}

/// Content followed by a trailing chevron, for custom-styled tappable rows outside of a `List`.
private struct DisclosureRow<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        HStack {
            content
            Spacer()
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
    }
}
