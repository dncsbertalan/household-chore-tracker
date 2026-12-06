import SwiftUI

struct SuccessToast: View {
    let title: LocalizedStringKey
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        HStack(spacing: Theme.Spacing.md) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Theme.Colors.success)
            Text(title).font(.subheadline.weight(.semibold))
        }
        .padding(.horizontal, Theme.Spacing.xl)
        .padding(.vertical, Theme.Spacing.md)
        .background {
            if reduceTransparency {
                Capsule().fill(Theme.Colors.fill)
            }
        }
        .glassEffect(reduceTransparency ? .identity : .regular, in: Capsule())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("successToast")
        .allowsHitTesting(false)
    }
}

#Preview {
    SuccessToast(title: "Hello")
}
