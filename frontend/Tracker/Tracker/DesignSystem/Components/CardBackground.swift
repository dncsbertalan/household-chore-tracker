import SwiftUI

extension View {
    /// Pads the content and places it on a rounded card.
    /// - Parameter tint: When set, the card is a soft version of this color instead of the default card surface.
    func cardStyle(tint: Color? = nil) -> some View {
        padding(Theme.Spacing.lg)
            .background(tint.map { $0.opacity(Theme.Opacity.panel) } ?? Theme.Colors.card,
                        in: RoundedRectangle(cornerRadius: Theme.CornerRadius.xl))
    }
}
