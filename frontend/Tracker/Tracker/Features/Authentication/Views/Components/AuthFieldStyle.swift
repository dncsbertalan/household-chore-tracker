import SwiftUI

/// Large filled text field look used on the sign-in and sign-up screens.
struct AuthFieldStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.body)
            .padding(.horizontal, Theme.Spacing.lg)
            .frame(height: Theme.Size.textField)
            .background(Theme.Colors.fill, in: RoundedRectangle(cornerRadius: Theme.CornerRadius.lg))
    }
}

extension View {
    func authFieldStyle() -> some View { modifier(AuthFieldStyle()) }
}
