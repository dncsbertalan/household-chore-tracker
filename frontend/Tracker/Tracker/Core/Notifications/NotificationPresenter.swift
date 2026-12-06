import SwiftUI
import UIKit

private struct NotificationBanner: View {
    let banner: InAppNotifications.Banner
    let dismiss: () -> Void

    var body: some View {
        HStack(spacing: Theme.Spacing.md) {
            Button {
                banner.action?()
                dismiss()
            } label: {
                HStack(spacing: Theme.Spacing.md) {
                    Image(systemName: banner.symbol).foregroundStyle(.tint)
                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Text(banner.title).font(.headline)
                        Text(banner.message).font(.subheadline)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .disabled(banner.action == nil)
            Button { dismiss() } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityLabel("Dismiss notification")
        }
        .buttonStyle(.plain)
        .padding(Theme.Spacing.md)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Theme.CornerRadius.lg))
        .padding(.horizontal, Theme.Spacing.lg)
        .padding(.vertical, Theme.Spacing.sm)
    }
}

// A scene-local, non-key window puts the banner above native sheets. Only the
// banner's hosting view accepts touches; the rest of the scene stays interactive.
struct NotificationPresenter: UIViewRepresentable {
    let manager: InAppNotifications
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    final class OverlayWindow: UIWindow {
        weak var bannerView: UIView?

        override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
            guard let bannerView, bannerView.frame.contains(point) else { return nil }
            return super.hitTest(point, with: event)
        }
    }

    final class Anchor: UIView {
        var overlay: OverlayWindow?
        var host: UIHostingController<AnyView>?
        var displayed: UUID?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard let scene = window?.windowScene else {
                overlay = nil
                host = nil
                displayed = nil
                return
            }
            guard overlay == nil else { return }
            let overlay = OverlayWindow(windowScene: scene)
            let root = UIViewController()
            root.view.backgroundColor = .clear
            let host = UIHostingController(rootView: AnyView(EmptyView()))
            host.sizingOptions = .intrinsicContentSize
            root.addChild(host)
            root.view.addSubview(host.view)
            host.didMove(toParent: root)
            host.view.backgroundColor = .clear
            host.view.translatesAutoresizingMaskIntoConstraints = false
            let safe = root.view.safeAreaLayoutGuide
            NSLayoutConstraint.activate([
                host.view.topAnchor.constraint(equalTo: safe.topAnchor),
                host.view.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
                host.view.trailingAnchor.constraint(equalTo: safe.trailingAnchor)
            ])
            overlay.rootViewController = root
            overlay.windowLevel = .normal + 1
            overlay.bannerView = host.view
            self.overlay = overlay
            self.host = host
        }
    }

    func makeUIView(context: Context) -> Anchor { Anchor() }

    func updateUIView(_ anchor: Anchor, context: Context) {
        let id = manager.current?.id
        guard let host = anchor.host, let window = anchor.overlay else { return }
        if let banner = manager.current {
            host.rootView = AnyView(NotificationBanner(banner: banner, dismiss: manager.advance).environment(\.locale, locale))
            window.isHidden = false
            if anchor.displayed != banner.id {
                host.view.alpha = 0
                UIView.animate(withDuration: reduceMotion ? 0 : 0.2) { host.view.alpha = 1 }
            }
        } else if anchor.displayed != nil {
            UIView.animate(withDuration: reduceMotion ? 0 : 0.2) {
                host.view.alpha = 0
            } completion: { _ in
                if manager.current == nil { window.isHidden = true }
            }
        }
        anchor.displayed = id
    }
}
