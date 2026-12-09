import SwiftUI

/// Top of the household screen: its description and a glance at how the household's chores are going.
struct HouseholdOverview: View {
    let household: HouseholdResponse
    let chores: [ChoreResponse]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            if household.imageUrl != nil || !(household.description ?? "").isEmpty {
                HStack(spacing: Theme.Spacing.md) {
                    if household.imageUrl != nil {
                        HouseholdPicture(imageURL: household.imageUrl, size: Theme.Size.iconTile)
                    }
                    if let description = household.description, !description.isEmpty {
                        Text(description)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            HStack(spacing: Theme.Spacing.sm) {
                stat(household.members.count, "Members", systemImage: "person.2", tint: Theme.Colors.brand)
                stat(open, "To do", systemImage: "checklist", tint: Theme.Colors.accent)
                stat(overdue, "Overdue", systemImage: "exclamationmark.circle",
                     tint: overdue > 0 ? Theme.Colors.danger : Theme.Colors.muted)
            }
        }
        .padding(.horizontal, Theme.Spacing.xxs)
    }

    private var open: Int {
        let now = Date.now
        return chores.filter { [.overdue, .today, .inProgress, .anytime, .approval].contains($0.section(at: now)) }.count
    }

    private var overdue: Int {
        let now = Date.now
        return chores.filter { $0.section(at: now) == .overdue }.count
    }

    private func stat(_ value: Int, _ title: LocalizedStringKey, systemImage: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Image(systemName: systemImage).foregroundStyle(tint)
            Text(value, format: .number).font(.title2.bold()).monospacedDigit().contentTransition(.numericText())
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Spacing.md)
        .background(Theme.Colors.card, in: RoundedRectangle(cornerRadius: Theme.CornerRadius.lg))
        .accessibilityElement(children: .combine)
    }
}
