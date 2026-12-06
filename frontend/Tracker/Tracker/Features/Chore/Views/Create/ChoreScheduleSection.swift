import SwiftUI

/// Form section for how a chore repeats and its scheduled and due dates.
struct ChoreScheduleSection: View {
    @Bindable var viewModel: CreateChoreViewModel

    var body: some View {
        Section {
            Picker("Repeat", selection: $viewModel.pattern) {
                ForEach(ChoreCreationPattern.allCases) { Text($0.label).tag($0) }
            }
            if viewModel.pattern.isRecurring {
                Stepper("Every \(viewModel.recurrenceInterval)", value: $viewModel.recurrenceInterval, in: 1...Int(Int32.max))
                Picker("Unit", selection: $viewModel.recurrenceUnit) {
                    ForEach(ChoreRecurrenceUnit.allCases) { Text($0.label).tag($0) }
                }
            }
            if viewModel.pattern != .onDemand { dates }
        } header: {
            Text("Schedule")
        } footer: {
            footer
        }
    }

    @ViewBuilder private var dates: some View {
        if viewModel.pattern != .fixed {
            Toggle("Scheduled date", isOn: $viewModel.hasScheduledDate)
        }
        if viewModel.pattern == .fixed || viewModel.hasScheduledDate {
            DatePicker("Scheduled", selection: $viewModel.scheduledAt)
        }
        Toggle("Due date", isOn: $viewModel.hasDueDate)
        if viewModel.hasDueDate {
            DatePicker("Due", selection: $viewModel.dueAt)
        }
        if let scheduled = viewModel.request.scheduledAt, let due = viewModel.request.dueAt, due < scheduled {
            Text("Due date must be on or after the scheduled date.").foregroundStyle(Theme.Colors.danger)
        }
    }

    @ViewBuilder private var footer: some View {
        if viewModel.pattern.isRecurring {
            Text(ChoreResponse.Schedule(scheduleType: viewModel.pattern.rawValue, recurrenceUnit: viewModel.recurrenceUnit,
                                        recurrenceInterval: viewModel.recurrenceInterval, startsAt: viewModel.scheduledAt,
                                        timeZoneIdentifier: viewModel.timeZoneIdentifier).summary)
        } else {
            Text(patternDescription)
        }
    }

    private var patternDescription: LocalizedStringKey {
        switch viewModel.pattern {
        case .once:
            "Create a chore to complete once. You can optionally set a scheduled date and a due date."
        case .fixed:
            "Repeat at a fixed interval from the scheduled date. Completing the chore later does not shift its schedule."
        case .afterCompletion:
            "Repeat after the selected interval has passed since completion. The scheduled date and due date apply to the first occurrence."
        case .onDemand:
            "Create a reusable chore with no automatic schedule. Start a new occurrence whenever it is needed."
        }
    }
}
