import SwiftUI

/// Full-width prominent button that shows a spinner while its action runs.
struct AuthPrimaryButton: View {
    let title: LocalizedStringKey
    let isLoading: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if isLoading {
                    ProgressView().tint(.white)
                } else {
                    Text(title)
                }
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .frame(height: Theme.Size.primaryButton)
        }
        .buttonStyle(.glassProminent)
    }
}
