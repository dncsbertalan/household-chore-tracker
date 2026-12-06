import SwiftUI

/// Shared scaffold of the sign-in and sign-up screens: header, form and footer in a centered, scrollable column.
struct AuthScreenLayout<Header: View, Form: View, Footer: View>: View {
    @ViewBuilder let header: Header
    @ViewBuilder let form: Form
    @ViewBuilder let footer: Footer

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 0) {
                    Spacer(minLength: 72)
                    header.padding(.bottom, Theme.Spacing.huge)
                    form
                    Spacer(minLength: Theme.Spacing.huge)
                    footer
                }
                .frame(maxWidth: 400)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 28)
                .frame(minHeight: geometry.size.height)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.Colors.background)
        }
    }
}
