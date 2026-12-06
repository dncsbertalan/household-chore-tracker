import SwiftUI

/// A small card with one labeled fact about a chore, such as its due date or completion count.
struct ChoreFactCard: View {
    enum Value {
        case date(Date)
        case count(Int)
        case text(String)
    }

    let label: LocalizedStringKey
    let symbol: String
    let color: Color
    let value: Value

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Image(systemName: symbol).foregroundStyle(color)
            Text(label).font(.subheadline).foregroundStyle(.secondary)
            switch value {
            case .date(let date):
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text(date, format: .relative(presentation: .named)).font(.title3.weight(.semibold))
                    Text(date.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(.secondary)
                }
            case .count(let count):
                Text(count, format: .number).font(.title3.weight(.semibold))
            case .text(let text):
                Text(text).font(.title3.weight(.semibold))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .cardStyle()
        .accessibilityElement(children: .combine)
    }
}
