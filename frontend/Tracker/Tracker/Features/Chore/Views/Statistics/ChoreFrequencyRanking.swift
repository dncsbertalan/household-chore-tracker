import SwiftUI

/// The five most completed chores, each with a bar relative to the top one.
struct ChoreFrequencyRanking: View {
    let report: ChoreStatisticsResponse

    var body: some View {
        let ranked = Array(report.ranking.prefix(5))
        Text("Most completed chores").font(.headline)
        ForEach(ranked) { chore in
            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                LabeledContent(chore.title) { Text(chore.count, format: .number).bold() }
                ProgressView(value: Double(chore.count), total: Double(ranked.first?.count ?? 1))
                    .tint(Theme.Colors.brandSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, Theme.Spacing.xs)
            .accessibilityElement(children: .combine)
        }
    }
}
