import SwiftUI

/// The assistant's draft: what it suggests and why, laid out like the chore will be created.
struct ChoreSuggestionCard: View {
    let suggestion: ChoreSuggestionResponse
    let household: HouseholdResponse

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Label("Suggested chore", systemImage: "sparkles")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.Colors.brand)
                Text(suggestion.title).font(.title3.bold())
                if let description = suggestion.description, !description.isEmpty {
                    Text(description).foregroundStyle(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                fact(schedule, systemImage: suggestion.pattern.isRecurring ? "repeat" : suggestion.pattern == .onDemand ? "hand.tap" : "1.circle")
                if let date = suggestion.scheduledAt {
                    fact("Starts \(date.formatted(date: .abbreviated, time: .shortened))", systemImage: "calendar")
                }
                if let date = suggestion.dueAt {
                    fact("Due \(date.formatted(date: .abbreviated, time: .shortened))", systemImage: "clock")
                }
                if assignees.isEmpty {
                    fact(String(localized: "Anyone in the household"), systemImage: "person.2")
                } else {
                    HStack(spacing: Theme.Spacing.sm) {
                        Image(systemName: "person.2").frame(width: Theme.Spacing.xxl).foregroundStyle(.secondary)
                        AvatarStack(members: assignees)
                    }
                    .font(.subheadline)
                }
                if suggestion.requiredApprovalCount > 0 {
                    fact(String(localized: "Needs \(suggestion.requiredApprovalCount) approvals"), systemImage: "checkmark.seal")
                }
            }

            Text(suggestion.explanation)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(Theme.Spacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.Colors.fill, in: RoundedRectangle(cornerRadius: Theme.CornerRadius.md))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private var assignees: [HouseholdMemberResponse] {
        household.members.filter { suggestion.assignedMemberIds.contains($0.id) }
    }

    private var schedule: String {
        guard suggestion.pattern.isRecurring, let unit = suggestion.recurrenceUnit else { return suggestion.pattern.label }
        return ChoreResponse.Schedule(scheduleType: suggestion.pattern.rawValue, recurrenceUnit: unit,
                                      recurrenceInterval: suggestion.recurrenceInterval).summary
    }

    private func fact(_ text: String, systemImage: String) -> some View {
        HStack(spacing: Theme.Spacing.sm) {
            Image(systemName: systemImage).frame(width: Theme.Spacing.xxl).foregroundStyle(.secondary)
            Text(text)
        }
        .font(.subheadline)
    }
}

/// Placeholder shown where the draft will appear while the assistant works.
struct ChoreSuggestionPlaceholder: View {
    let stage: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            Label("Suggested chore", systemImage: "sparkles")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.Colors.brand)
            ForEach([0.7, 1.0, 0.85, 0.5], id: \.self) { width in
                RoundedRectangle(cornerRadius: Theme.CornerRadius.xs)
                    .fill(Theme.Colors.fill)
                    .frame(height: Theme.Spacing.md)
                    .containerRelativeFrame(.horizontal) { length, _ in length * width * 0.75 }
            }
            ShimmeringText(text: stage).font(.subheadline)
                .contentTransition(.opacity)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(stage))
    }
}
