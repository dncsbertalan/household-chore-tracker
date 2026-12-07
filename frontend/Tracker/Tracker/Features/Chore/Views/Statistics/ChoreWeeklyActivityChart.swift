import Charts
import SwiftUI

/// Total completions and a bar per week.
struct ChoreWeeklyActivityChart: View {
    let report: ChoreStatisticsResponse
    let calendar: Calendar

    var body: some View {
        let counts = report.weeklyTotals
        VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
            LabeledContent("Completed chores") {
                Text(counts.reduce(0, +), format: .number).font(.title2.bold())
            }
            Chart(counts.indices, id: \.self) { index in
                if let date = report.weekDate(index, calendar: calendar) {
                    BarMark(x: .value("Week", date, unit: .day), y: .value("Completions", counts[index]), width: .ratio(0.7))
                        .cornerRadius(Theme.CornerRadius.xs)
                        .foregroundStyle(Theme.Colors.brand)
                        .accessibilityLabel(date.formatted(date: .abbreviated, time: .omitted))
                        .accessibilityValue(String(counts[index]))
                }
            }
            .chartXAxis {
                AxisMarks(values: [0, 2, 4, 6].compactMap { report.weekDate($0, calendar: calendar) }) {
                    AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                }
            }
            .frame(height: 190)
        }
        .padding(.vertical, Theme.Spacing.sm)
    }
}
