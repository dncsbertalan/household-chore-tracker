import SwiftUI

/// Eight-week completion statistics for one household. Keeps its state locally; it only needs a repository.
struct ChoreStatisticsView: View {
    private enum Metric: String, CaseIterable {
        case weekly = "Activity", deadlines = "Deadlines", frequency = "Frequency"
    }
    let households: [HouseholdSummaryResponse]
    let repository: any ChoreRepositoryProtocol
    @Environment(\.timeZone) private var zone
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var householdId: UUID?
    @State private var metric = Metric.weekly
    @State private var report: ChoreStatisticsResponse?
    @State private var errorMessage: String?
    /// Identifies the newest load, so a slow earlier response cannot overwrite a newer one.
    @State private var request = UUID()
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar
    }

    init(households: [HouseholdSummaryResponse], preferredHousehold: UUID?, repository: any ChoreRepositoryProtocol) {
        self.households = households
        self.repository = repository
        let selected = households.first { $0.id == preferredHousehold } ?? households.first
        _householdId = State(initialValue: selected?.id)
    }

    var body: some View {
        List {
            if households.count > 1 {
                Picker("Household", selection: $householdId) {
                    ForEach(households) { Text($0.name).tag(Optional($0.id)) }
                }
            } else if let household = households.first { Label(household.name, systemImage: "house") }
            if householdId != nil {
                if typeSize.isAccessibilitySize { metricPicker.pickerStyle(.menu) }
                else { metricPicker.pickerStyle(.segmented) }
                if let report {
                    Section {
                        if report.buckets.isEmpty {
                            ContentUnavailableView("No completions in this period", systemImage: "chart.bar")
                        } else {
                            switch metric {
                            case .weekly: ChoreWeeklyActivityChart(report: report, calendar: calendar)
                            case .deadlines: ChoreDeadlineSummary(report: report)
                            case .frequency: ChoreFrequencyRanking(report: report)
                            }
                        }
                    } header: { Text("Last eight weeks") }
                    footer: { Text("Finalized completions are counted by the date the work was submitted. The current week is included.") }
                }
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.secondary)
                    Button("Refresh") { Task { await load(reset: false) } }
                } else if report == nil { ProgressView() }
            } else {
                ContentUnavailableView("No household available", systemImage: "house")
            }
        }
        .navigationTitle("Chore statistics")
        .navigationBarTitleDisplayMode(.inline)
        .smoothScrollEdges()
        .task(id: [householdId?.uuidString ?? "", zone.identifier]) { await load(reset: true) }
        .refreshable { await load(reset: false) }
    }

    private var metricPicker: some View {
        Picker("Statistic", selection: $metric) {
            ForEach(Metric.allCases, id: \.self) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
        }
    }

    private func load(reset: Bool) async {
        let token = UUID()
        request = token
        if reset { report = nil }
        errorMessage = nil
        guard let householdId else { return }
        do {
            let result = try await repository.statistics(householdId: householdId, timeZone: zone.identifier)
            guard request == token, !Task.isCancelled else { return }
            report = result
        } catch {
            if request == token && !Task.isCancelled { errorMessage = error.localizedDescription }
        }
    }
}
