import SwiftUI

/// Icon, title, schedule and status badge at the top of the chore detail screen.
struct ChoreDetailHeader: View {
    let detail: ChoreDetailPresentation

    var body: some View {
        VStack(spacing: Theme.Spacing.md) {
            IconTile(systemImage: detail.icon, tint: Theme.Colors.brand)
            VStack(spacing: Theme.Spacing.xs) {
                Text(detail.chore.title)
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Text(detail.chore.schedule?.summary ?? String(localized: "Just once"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            StatusBadge(title: LocalizedStringKey(detail.status), systemImage: detail.symbol, tint: detail.tint)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }
}
