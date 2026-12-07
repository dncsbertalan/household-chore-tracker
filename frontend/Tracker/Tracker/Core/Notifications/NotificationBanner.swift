import SwiftUI

/// The in-app notification card. Its action state is local: the banner runs an action,
/// shows progress, then a short confirmation before it leaves.
struct NotificationBanner: View {
    let banner: InAppNotifications.Banner
    var hold: () -> Void = {}
    var dismiss: (Duration) -> Void = { _ in }

    private enum Phase: Equatable {
        case idle, working(UUID), done(UUID), failed(String?)
    }

    @State private var phase = Phase.idle
    @State private var remaining = 1.0
    @State private var drag: CGFloat = 0
    @State private var appeared = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: Theme.CornerRadius.xxl) }
    private var isCountingDown: Bool { phase == .idle }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            Button {
                banner.open?()
                dismiss(.zero)
            } label: { header }
                .buttonStyle(.plain)
                .disabled(banner.open == nil)
            if !banner.actions.isEmpty { footer }
        }
        .padding(Theme.Spacing.lg)
        .background {
            LinearGradient(colors: [banner.tint.opacity(Theme.Opacity.badge), .clear],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .clipShape(shape)
            if reduceTransparency { shape.fill(Theme.Colors.card) }
        }
        .glassEffect(reduceTransparency ? .identity : .regular, in: shape)
        .overlay(alignment: .bottom) { countdown }
        .shadow(color: .black.opacity(0.12), radius: 18, y: 8)
        .offset(y: drag < 0 ? drag : drag / 4)
        .gesture(swipeToDismiss)
        .padding(.horizontal, Theme.Spacing.lg)
        .padding(.top, Theme.Spacing.sm)
        .sensoryFeedback(.success, trigger: phase) { _, new in if case .done = new { true } else { false } }
        .sensoryFeedback(.error, trigger: phase) { _, new in if case .failed = new { true } else { false } }
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: Text("Dismiss notification")) { dismiss(.zero) }
        .accessibilityIdentifier("notificationBanner")
        .onAppear {
            appeared = true
            let total = banner.actions.isEmpty ? InAppNotifications.plainDuration : InAppNotifications.actionableDuration
            withAnimation(.linear(duration: Double(total.components.seconds))) { remaining = 0 }
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.md) {
            Image(systemName: banner.symbol)
                .font(.title3.weight(.semibold))
                .foregroundStyle(banner.tint)
                .frame(width: Theme.Size.rowTile, height: Theme.Size.rowTile)
                .background(banner.tint.opacity(Theme.Opacity.badge), in: Circle())
                .symbolEffect(.bounce, options: .nonRepeating, value: appeared)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(banner.title).font(.subheadline.weight(.semibold))
                Text(banner.message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if banner.open != nil {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .padding(.top, Theme.Spacing.xs)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var footer: some View {
        if case .done(let id) = phase, let success = banner.actions.first(where: { $0.id == id })?.success {
            Label(success, systemImage: "checkmark.circle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.Colors.success)
                .frame(maxWidth: .infinity, minHeight: Theme.Size.minTapTarget)
                .transition(.scale(scale: 0.8).combined(with: .opacity))
        } else {
            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                if case .failed(let message) = phase {
                    Label {
                        if let message { Text(verbatim: message) } else { Text("This is no longer waiting for you.") }
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                    }
                        .font(.footnote)
                        .foregroundStyle(Theme.Colors.danger)
                        .transition(.opacity)
                }
                HStack(spacing: Theme.Spacing.sm) {
                    ForEach(banner.actions) { action in actionButton(action) }
                }
            }
            .transition(.opacity)
        }
    }

    @ViewBuilder
    private func actionButton(_ action: InAppNotifications.Action) -> some View {
        let button = Button { run(action) } label: {
            ZStack {
                Group {
                    if let symbol = action.symbol { Label(action.title, systemImage: symbol) } else { Text(action.title) }
                }
                .opacity(phase == .working(action.id) ? 0 : 1)
                if phase == .working(action.id) { ProgressView() }
            }
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity)
        }
        .controlSize(.large)
        .disabled(phase != .idle && !isFailed)
        if action.isPrimary {
            button.buttonStyle(.glassProminent).tint(banner.tint)
        } else {
            button.buttonStyle(.glass)
        }
    }

    private var isFailed: Bool { if case .failed = phase { true } else { false } }

    @ViewBuilder
    private var countdown: some View {
        if isCountingDown {
            GeometryReader { proxy in
                Capsule()
                    .fill(banner.tint.opacity(0.5))
                    .frame(width: proxy.size.width * remaining, height: 3)
            }
            .frame(height: 3)
            .padding(.horizontal, Theme.Spacing.xxl)
            .padding(.bottom, Theme.Spacing.xs)
            .transition(.opacity)
            .accessibilityHidden(true)
        }
    }

    private var swipeToDismiss: some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { drag = $0.translation.height }
            .onEnded { value in
                if value.translation.height < -30 || value.predictedEndTranslation.height < -80 {
                    dismiss(.zero)
                } else {
                    withAnimation(.spring) { drag = 0 }
                }
            }
    }

    private func run(_ action: InAppNotifications.Action) {
        hold()
        withAnimation(.snappy) { phase = .working(action.id) }
        Task {
            do {
                try await action.perform()
                guard action.success != nil else { return dismiss(.zero) }
                withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { phase = .done(action.id) }
                dismiss(.seconds(1.6))
            } catch {
                let message = error is InAppNotifications.Unavailable ? nil : error.localizedDescription
                withAnimation(.snappy) { phase = .failed(message) }
                dismiss(.seconds(8))
            }
        }
    }
}

#Preview {
    VStack(spacing: Theme.Spacing.lg) {
        NotificationBanner(banner: .init(title: "Approval needed", message: "Anna finished Dishes. Take a look?",
                                         symbol: "person.badge.clock.fill", tint: Theme.Colors.warning, open: {},
                                         actions: [.init(title: "Review") {},
                                                   .init(title: "Approve", symbol: "checkmark", isPrimary: true, success: "Approved") {}]))
        NotificationBanner(banner: .init(title: "Chore completed", message: "Anna completed Dishes.",
                                         symbol: "checkmark.circle.fill", tint: Theme.Colors.success, open: {}))
    }
}
