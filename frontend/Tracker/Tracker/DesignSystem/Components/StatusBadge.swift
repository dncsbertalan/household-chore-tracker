import SwiftUI

/// A small tinted capsule that labels a status, such as "Overdue" or "Accepted".
struct StatusBadge: View {
    let title: LocalizedStringKey
    var systemImage: String?
    var tint: Color

    var body: some View {
        Group {
            if let systemImage {
                Label(title, systemImage: systemImage)
            } else {
                Text(title)
            }
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(tint)
        .padding(.horizontal, Theme.Spacing.md)
        .padding(.vertical, Theme.Spacing.sm - Theme.Spacing.xxs)
        .background(tint.opacity(Theme.Opacity.badge), in: Capsule())
    }
}

#Preview {
    VStack(spacing: Theme.Spacing.md) {
        StatusBadge(title: "Overdue", systemImage: "exclamationmark.circle", tint: Theme.Colors.danger)
        StatusBadge(title: "Accepted", tint: Theme.Colors.success)
    }
}
