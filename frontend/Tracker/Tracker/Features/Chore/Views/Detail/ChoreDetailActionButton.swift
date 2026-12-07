import SwiftUI

/// Full-width floating button for one chore action. "Request changes" is styled as a quiet destructive button.
struct ChoreDetailActionButton: View {
    let action: ChoreDetailAction
    let isRunning: Bool
    let onTap: () -> Void

    var body: some View {
        if action.isReject {
            button.buttonStyle(.glass).foregroundStyle(Theme.Colors.danger)
        } else {
            button.buttonStyle(.glassProminent).tint(Theme.Colors.accent)
        }
    }

    private var button: some View {
        Button(action: onTap) {
            HStack(spacing: Theme.Spacing.sm) {
                if isRunning { ProgressView() }
                Text(action.title).font(.headline)
            }
            .frame(maxWidth: .infinity, minHeight: Theme.Size.minTapTarget)
        }
        .buttonBorderShape(.capsule)
    }
}
