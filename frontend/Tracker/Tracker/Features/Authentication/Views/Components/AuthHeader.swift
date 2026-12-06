import SwiftUI

/// App icon, title and subtitle at the top of the sign-in and sign-up screens.
struct AuthHeader: View {
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey

    var body: some View {
        VStack(spacing: Theme.Spacing.xl) {
            IconTile(systemImage: "house", background: Theme.Colors.fill)
            VStack(spacing: Theme.Spacing.sm) {
                Text(title)
                    .font(.system(size: 32, weight: .bold))
                    .fontDesign(.rounded)
                    .tracking(-0.8)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
    }
}
