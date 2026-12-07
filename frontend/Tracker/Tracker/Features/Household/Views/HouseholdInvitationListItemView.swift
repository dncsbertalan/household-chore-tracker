//
//  HouseholdInvitationListItemView.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 17..
//

import SwiftUI

struct HouseholdInvitationListItemView: View {
    let invitation: HouseholdInvitationResponse
    var isProcessing = false
    let onAccept: (() -> Void)?
    let onDecline: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
            header
            details
            
            if isPending {
                actions
            }
        }
        .padding(Theme.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .containerShape(.rect(cornerRadius: Theme.CornerRadius.xxxl))
        .background(
            RoundedRectangle(cornerRadius: Theme.CornerRadius.xxl)
                .fill(Theme.Colors.fill)
        )
        .shadow(color: .black.opacity(0.05), radius: 10, x: 0, y: 4)
    }
}

// MARK: - Subviews
private extension HouseholdInvitationListItemView {
    var header: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.md) {
            ZStack {
                ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                    .fill(
                        LinearGradient(
                            colors: [
                                Theme.Colors.info.opacity(0.18),
                                Color.purple.opacity(0.12)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 50, height: 50)

                Image(systemName: "house.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.primary)
            }

            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                Text(invitation.householdName)
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                    .lineLimit(2)

                statusCapsule
            }

            Spacer()

            if isProcessing {
                ProgressView().accessibilityLabel("household.invitation.isProcessingAction")
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    var details: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            HStack(spacing: Theme.Spacing.sm) {
                AvatarView(firstName: invitation.invitedByFirstName, lastName: invitation.invitedByLastName,
                           userID: invitation.invitedByUserId, size: Theme.AvatarSize.tiny)
                Text("Invited by \(invitation.invitedByFirstName) \(invitation.invitedByLastName)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            infoRow(
                icon: "calendar",
                text: "Sent \(invitation.createdAt.formatted(date: .abbreviated, time: .omitted))"
            )

            infoRow(
                icon: "clock",
                text: "Expires \(invitation.expiresAt.formatted(date: .abbreviated, time: .shortened))"
            )
        }
    }

    var actions: some View {
        HStack(spacing: Theme.Spacing.md) {
            Button {
                onDecline?()
            } label: {
                Text("Decline")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Theme.Spacing.md)
            }
            .buttonStyle(.glass)
            .disabled(!isPending || isProcessing)
            
            Button {
                onAccept?()
            } label: {
                Text("Accept")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Theme.Spacing.md)
            }
            .buttonStyle(.glassProminent)
            .disabled(!isPending || isProcessing)
        }
        .padding(.top, Theme.Spacing.xs)
    }

    var statusCapsule: some View {
        StatusBadge(title: invitation.status.label, tint: statusColor)
    }

    var isPending: Bool {
        invitation.status == .pending
    }

    var statusColor: Color {
        switch invitation.status {
        case .pending: Theme.Colors.warning
        case .accepted: Theme.Colors.success
        case .declined: Theme.Colors.danger
        case .expired, .revoked: Theme.Colors.muted
        }
    }

    func infoRow(icon: String, text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.sm) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 16)

            Text(text)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}

#Preview {
    HouseholdInvitationListItemView(invitation: HouseholdInvitationResponse.mockData, onAccept: nil, onDecline: nil)
}
