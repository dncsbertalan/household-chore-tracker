import SwiftUI

/// A large rounded square holding an SF Symbol, used at the top of detail and onboarding screens.
struct IconTile: View {
    let systemImage: String
    var tint: Color = Theme.Colors.accent
    /// Defaults to a soft version of `tint`.
    var background: Color?

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 34, weight: .medium))
            .foregroundStyle(tint)
            .frame(width: Theme.Size.iconTile, height: Theme.Size.iconTile)
            .background(background ?? tint.opacity(Theme.Opacity.badge),
                        in: RoundedRectangle(cornerRadius: Theme.CornerRadius.xxl))
            .accessibilityHidden(true)
    }
}

#Preview {
    HStack {
        IconTile(systemImage: "calendar", tint: Theme.Colors.brand)
        IconTile(systemImage: "house", background: Theme.Colors.fill)
    }
}
