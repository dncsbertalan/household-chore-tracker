//
//  HouseholdListItemView.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 17..
//

import SwiftUI

/// One household on the households screen: its name and description, the user's role, and who is in it.
struct HouseholdListItemView: View {
    let household: HouseholdSummaryResponse
    /// The signed-in user, to show their role in the household.
    var currentUserId: UUID?
    private static let maxAvatars = 4

    private var myRole: String? {
        household.members.first { $0.userId == currentUserId }?.householdRole.name
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            HStack(spacing: Theme.Spacing.md) {
                HouseholdPicture(imageURL: household.imageUrl, size: Theme.Size.rowTile + Theme.Spacing.sm)
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    Text(household.name)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                    if let description = household.description, !description.isEmpty {
                        Text(description)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }

            HStack(spacing: Theme.Spacing.sm) {
                avatars
                Spacer(minLength: 0)
                if let myRole {
                    StatusBadge(title: "\(myRole)", systemImage: "person.badge.key", tint: Theme.Colors.brand)
                }
            }

            Label("\(household.members.count) members", systemImage: "person.2")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
        .contentShape(RoundedRectangle(cornerRadius: Theme.CornerRadius.xl))
        .accessibilityElement(children: .combine)
    }

    /// Overlapping avatars of the first few members, then a "+N" bubble for the rest.
    private var avatars: some View {
        HStack(spacing: -Theme.Spacing.sm) {
            ForEach(household.members.prefix(Self.maxAvatars)) { member in
                AvatarView(firstName: member.firstName, lastName: member.lastName, imageURL: member.profileImageUrl,
                           userID: member.userId, size: Theme.AvatarSize.small)
                    .overlay(Circle().stroke(Theme.Colors.card, lineWidth: 2))
            }
            if household.members.count > Self.maxAvatars {
                Text("+\(household.members.count - Self.maxAvatars)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: Theme.AvatarSize.small, height: Theme.AvatarSize.small)
                    .background(Theme.Colors.fill, in: Circle())
                    .overlay(Circle().stroke(Theme.Colors.card, lineWidth: 2))
            }
        }
        .accessibilityHidden(true)
    }
}

#Preview {
    HouseholdListItemView(household: PreviewHouseholdRepository.mockedData[0])
        .padding()
        .background(Theme.Colors.groupedBackground)
}
