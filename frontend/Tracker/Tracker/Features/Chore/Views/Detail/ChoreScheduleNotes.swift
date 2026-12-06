import SwiftUI

/// Short notes about how the chore repeats and whether completions need approval.
struct ChoreScheduleNotes: View {
    let detail: ChoreDetailPresentation

    private var chore: ChoreResponse { detail.chore }
    private var showsTitle: Bool {
        chore.isOnDemand || chore.schedule == nil || chore.occurrence?.scheduledAt != nil || detail.required > 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            if showsTitle {
                Text("Chore information").font(.headline).accessibilityAddTraits(.isHeader)
            }
            if chore.isOnDemand {
                Label("Start this chore whenever it is needed.", systemImage: "hand.tap")
            } else if chore.schedule == nil {
                Label("This chore does not repeat.", systemImage: "1.circle")
            } else if let start = chore.occurrence?.scheduledAt {
                LabeledContent { Text(start.formatted()) } label: { Label("Scheduled", systemImage: "calendar") }
            }
            if chore.schedule?.scheduleType == "AFTER_COMPLETION", detail.required > 0 {
                Label("The next interval starts when the final approval arrives.", systemImage: "repeat")
            }
            if detail.required > 0 && chore.pendingCompletion == nil {
                Label("Required approvals: \(detail.required)", systemImage: "person.2.badge.gearshape")
            }
        }
        .font(.subheadline)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
