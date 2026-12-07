import SwiftUI

/// On-time rate and how many completions were on time, late or had no deadline.
struct ChoreDeadlineSummary: View {
    let report: ChoreStatisticsResponse

    var body: some View {
        let onTime = report.buckets.reduce(0) { $0 + $1.onTime }
        let late = report.buckets.reduce(0) { $0 + $1.late }
        let undated = report.buckets.reduce(0) { $0 + $1.undated }
        if onTime + late > 0 {
            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                LabeledContent("On-time rate") {
                    Text(Double(onTime) / Double(onTime + late), format: .percent.precision(.fractionLength(0)))
                        .font(.title2.bold())
                }
                ProgressView(value: Double(onTime), total: Double(onTime + late))
                    .tint(Theme.Colors.success)
            }
            .padding(.vertical, Theme.Spacing.xs)
        }
        LabeledContent { Text(onTime, format: .number) } label: { Label("Completed on time", systemImage: "checkmark.circle") }
        LabeledContent { Text(late, format: .number) } label: { Label("Completed late", systemImage: "clock") }
        LabeledContent { Text(undated, format: .number) } label: { Label("Without a deadline", systemImage: "calendar.badge.minus") }
    }
}
