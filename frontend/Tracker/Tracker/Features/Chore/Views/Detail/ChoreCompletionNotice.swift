import SwiftUI

/// Dismissible confirmation shown after the user acts on a chore, with the next date for repeating chores.
struct ChoreCompletionNotice: View {
    let notice: String
    let chore: ChoreResponse
    let onDismiss: () -> Void

    private var nextScheduled: Date? {
        guard notice == "Chore completed" || notice == "Completion finalized", chore.schedule?.recurrenceUnit != nil else { return nil }
        return chore.occurrence?.scheduledAt
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Label(LocalizedStringKey(notice), systemImage: "checkmark.circle.fill")
                    .font(.subheadline.bold())
                    .foregroundStyle(Theme.Colors.success)
                if let nextScheduled {
                    Text("Next scheduled: \(nextScheduled.formatted())")
                }
            }
            Spacer()
            Button(action: onDismiss) {
                Label("Dismiss", systemImage: "xmark")
                    .labelStyle(.iconOnly)
                    .frame(minWidth: Theme.Size.minTapTarget, minHeight: Theme.Size.minTapTarget)
            }
        }
    }
}
