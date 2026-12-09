import SwiftUI

/// A member in a household's member list: avatar, name and role, and optionally how many chores they are assigned to.
/// Shared by the household screen and its settings so both lists look the same.
struct HouseholdMemberRow<Accessory: View>: View {
    let member: HouseholdMemberResponse
    let isCurrentUser: Bool
    /// Shown as a compact badge when set and above zero.
    var choreCount: Int?
    @ViewBuilder var accessory: () -> Accessory

    var body: some View {
        HStack(spacing: Theme.Spacing.md) {
            AvatarView(firstName: member.firstName, lastName: member.lastName, imageURL: member.profileImageUrl,
                       userID: member.userId, size: Theme.AvatarSize.medium)
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                HouseholdMemberNameView(member: member, isCurrentUser: isCurrentUser)
                Text(member.householdRole.name)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            // Separators start under the name on every row, whether the avatar is a photo or initials.
            .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
            Spacer(minLength: Theme.Spacing.sm)
            if let choreCount, choreCount > 0 { ChoreCountBadge(count: choreCount) }
            accessory()
        }
        .padding(.vertical, Theme.Spacing.xxs)
    }
}

extension HouseholdMemberRow where Accessory == EmptyView {
    init(member: HouseholdMemberResponse, isCurrentUser: Bool, choreCount: Int? = nil) {
        self.init(member: member, isCurrentUser: isCurrentUser, choreCount: choreCount) { EmptyView() }
    }
}

/// A checklist icon and a number, kept on one line; VoiceOver reads it as "3 chores".
private struct ChoreCountBadge: View {
    let count: Int

    var body: some View {
        HStack(spacing: Theme.Spacing.xs) {
            Image(systemName: "checklist")
            Text(count, format: .number).monospacedDigit()
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(Theme.Colors.brand)
        .padding(.horizontal, Theme.Spacing.sm)
        .padding(.vertical, Theme.Spacing.xs)
        .background(Theme.Colors.brand.opacity(Theme.Opacity.badge), in: Capsule())
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(count) chores"))
    }
}

#Preview {
    List {
        HouseholdMemberRow(member: .mockData, isCurrentUser: true, choreCount: 22)
        HouseholdMemberRow(member: .mockData2, isCurrentUser: false, choreCount: 1)
        HouseholdMemberRow(member: .mockData2, isCurrentUser: false)
    }
}
