import SwiftUI

/// Full-width button for one chore action. "Request changes" is styled as a quiet destructive button.
struct ChoreDetailActionButton: View {
    let action: ChoreDetailAction
    let isRunning: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: Theme.Spacing.sm) {
                if isRunning { ProgressView() }
                Text(action.title).font(.headline)
            }
            .frame(maxWidth: .infinity, minHeight: Theme.Size.minTapTarget)
        }
        .buttonStyle(.borderedProminent)
        .tint(action.isReject ? Theme.Colors.card : Theme.Colors.accent)
        .foregroundStyle(action.isReject ? Theme.Colors.danger : Color.white)
    }
}
