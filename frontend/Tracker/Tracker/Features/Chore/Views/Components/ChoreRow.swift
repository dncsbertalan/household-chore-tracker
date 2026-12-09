import SwiftUI

/// A chore as a list row: a tinted status tile, the title, when it is due and who it belongs to.
/// The Chores tab, the household screen and member profiles all use it, so a chore reads the same everywhere.
struct ChoreRow: View {
    let chore: ChoreResponse
    /// Pass the section the chore is listed under; otherwise it is computed for the current time.
    var section: ChoreSection?
    /// Shown when the user belongs to more than one household.
    var householdName: String?
    var isActing = false
    @Environment(\.container) private var container

    var body: some View {
        let state = section ?? chore.section(at: .now)
        HStack(spacing: Theme.Spacing.md) {
            ChoreStatusTile(symbol: state.symbol, tint: state.tint, isBusy: isActing)

            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(state == .idle ? chore.title : chore.occurrence?.title ?? chore.title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                timing(state)
                    .font(.subheadline)
                caption
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, Theme.Spacing.xs)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    /// The most useful time fact for the chore's state, colored when it needs attention.
    @ViewBuilder private func timing(_ state: ChoreSection?) -> some View {
        if state == .approval, let submission = chore.pendingCompletion {
            Text("\(submission.approvals?.count ?? 0) of \(submission.requiredApprovalCount ?? chore.requiredApprovalCount) approvals")
                .foregroundStyle(Theme.Colors.warning)
        } else if state == .idle {
            if let date = chore.completions?.first(where: { $0.status == "APPROVED" })?.submittedAt {
                Text("Last done \(date.formatted(.relative(presentation: .named)))").foregroundStyle(.secondary)
            } else {
                Text("Start it whenever it's needed").foregroundStyle(.secondary)
            }
        } else if let due = chore.occurrence?.dueAt, state != nil {
            Text("Due \(due.formatted(.relative(presentation: .named)))")
                .foregroundStyle(state == .overdue ? Theme.Colors.danger : .secondary)
        } else if state == .upcoming, let date = chore.occurrence?.scheduledAt {
            Text("Starts \(date.formatted(.relative(presentation: .named)))").foregroundStyle(.secondary)
        } else if state == nil {
            Text("Done").foregroundStyle(Theme.Colors.success)
        } else {
            Text("No deadline").foregroundStyle(.secondary)
        }
    }

    /// Who the chore belongs to, how often it repeats and which household it is in.
    private var caption: some View {
        HStack(spacing: Theme.Spacing.sm) {
            if chore.assignedMembers.isEmpty {
                Label("Anyone", systemImage: "person.2")
            } else {
                AvatarStack(members: chore.assignedMembers)
            }
            if let schedule = chore.schedule, schedule.recurrenceUnit != nil {
                Label(schedule.summary, systemImage: "repeat")
            }
            if let householdName {
                Label(householdName, systemImage: "house")
            }
            if container.offlineSync.isPending(chore.id) {
                Label("Waiting to sync", systemImage: "arrow.triangle.2.circlepath")
                    .foregroundStyle(Theme.Colors.warning)
                    .accessibilityIdentifier("syncPending")
            }
        }
        .labelStyle(CompactLabelStyle())
        .font(.caption)
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }
}

/// Rounded square holding a chore's status symbol.
struct ChoreStatusTile: View {
    let symbol: String
    let tint: Color
    var isBusy = false

    var body: some View {
        ZStack {
            if isBusy {
                ProgressView().controlSize(.small)
            } else {
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(tint)
                    .contentTransition(.symbolEffect(.replace))
            }
        }
        .frame(width: Theme.Size.rowTile, height: Theme.Size.rowTile)
        .background(tint.opacity(Theme.Opacity.badge), in: RoundedRectangle(cornerRadius: Theme.CornerRadius.md))
        .accessibilityHidden(true)
    }
}

/// Up to three overlapping avatars, followed by a count of the rest.
struct AvatarStack: View {
    let members: [HouseholdMemberResponse]
    var limit = 3

    var body: some View {
        HStack(spacing: Theme.Spacing.xs) {
            HStack(spacing: -Theme.Spacing.sm) {
                ForEach(members.prefix(limit)) { member in
                    AvatarView(firstName: member.firstName, lastName: member.lastName, imageURL: member.profileImageUrl,
                               userID: member.userId, size: Theme.AvatarSize.tiny)
                        .overlay(Circle().stroke(Theme.Colors.background, lineWidth: 1.5))
                }
            }
            Text(names)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(names)
    }

    private var names: String {
        let shown = members.prefix(members.count > limit ? 1 : 2).map { $0.nickname ?? $0.firstName }
        let rest = members.count - shown.count
        return rest > 0 ? "\(shown.joined(separator: ", ")) +\(rest)" : shown.joined(separator: ", ")
    }
}

/// Icon and title close together, for dense captions.
private struct CompactLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: Theme.Spacing.xxs) {
            configuration.icon.imageScale(.small)
            configuration.title
        }
    }
}
