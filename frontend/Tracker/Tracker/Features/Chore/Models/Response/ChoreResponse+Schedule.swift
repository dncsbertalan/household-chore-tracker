import Foundation

extension ChoreResponse.Schedule {
    var intervalDescription: String? {
        guard let recurrenceUnit else { return nil }
        var components = DateComponents()
        let unit: Calendar.Component = switch recurrenceUnit {
        case .hour: .hour
        case .day: .day
        case .week: .weekOfMonth
        case .month: .month
        case .year: .year
        }
        components.setValue(recurrenceInterval, for: unit)
        let formatter = DateComponentsFormatter()
        formatter.unitsStyle = .full
        return formatter.string(from: components)
    }

    var summary: String {
        guard let interval = intervalDescription else { return String(localized: "Whenever needed") }
        if scheduleType == "AFTER_COMPLETION" { return String(localized: "Every \(interval) after completion") }
        if recurrenceUnit == .week, recurrenceInterval == 1, let startsAt {
            let zone = TimeZone(identifier: timeZoneIdentifier) ?? .autoupdatingCurrent
            let weekday = startsAt.formatted(Date.FormatStyle(timeZone: zone).weekday(.wide))
            return String(localized: "Every \(weekday)")
        }
        return String(localized: "Every \(interval)")
    }
}
