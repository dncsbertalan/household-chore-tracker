import SwiftUI

/// Avatar, name and an optional caption for someone involved in a chore.
struct ChorePersonRow: View {
    let member: HouseholdMemberResponse?
    var isMe = false
    /// Name to show when the member is no longer part of the household.
    var fallback: String?
    var caption: String?

    var body: some View {
        HStack(spacing: Theme.Spacing.md) {
            avatar
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                if isMe { Text("\(name) (You)").font(.headline) } else { Text(name).font(.headline) }
                if let caption { Text(caption).font(.subheadline).foregroundStyle(.secondary) }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var name: String {
        member.map { $0.nickname ?? "\($0.firstName) \($0.lastName)" } ?? fallback ?? String(localized: "Household member")
    }

    @ViewBuilder private var avatar: some View {
        let size = Theme.AvatarSize.medium
        if let member {
            AvatarView(firstName: member.firstName, lastName: member.lastName, imageURL: member.profileImageUrl,
                       userID: member.userId, size: size)
        } else if let fallback {
            AvatarView(firstName: fallback, lastName: "", size: size)
        } else {
            Image(systemName: "person.fill")
                .frame(width: size, height: size)
                .background(.quaternary, in: Circle())
        }
    }
}
