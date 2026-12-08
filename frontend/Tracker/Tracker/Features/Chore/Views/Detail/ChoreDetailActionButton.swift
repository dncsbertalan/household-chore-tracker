import SwiftUI

/// Full-width liquid glass button for one chore action. The main action is prominent; "Request changes" is a quieter destructive button.
struct ChoreDetailActionButton: View {
    let action: ChoreDetailAction
    let isRunning: Bool
    let onTap: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        // Liquid glass: the main action is filled with the accent colour, Request changes is clear glass with a red label.
        if action.isReject {
            // A plain foreground style would keep the label red while disabled, so it is only set when enabled.
            button.buttonStyle(.glass).foregroundStyle(isEnabled ? AnyShapeStyle(Theme.Colors.danger) : AnyShapeStyle(.tertiary))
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
