import SwiftUI
import UIKit

private struct NotificationOverlay: View {
    let manager: InAppNotifications
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack {
            if let banner = manager.current {
                NotificationBanner(banner: banner, hold: manager.hold, dismiss: manager.dismiss(after:))
                    .id(banner.id)
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
            }
        }
        .frame(maxWidth: 600)
        .frame(maxWidth: .infinity)
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.45, dampingFraction: 0.8),
                   value: manager.current?.id)
    }
}

// A scene-local, non-key window puts the banner above native sheets. Only the
// banner's hosting view accepts touches; the rest of the scene stays interactive.
struct NotificationPresenter: UIViewRepresentable {
    let manager: InAppNotifications
    @Environment(\.locale) private var locale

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

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard let scene = window?.windowScene else {
                overlay = nil
                host = nil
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
        // Read before the guard so SwiftUI tracks it even when the window is not attached yet.
        let visible = manager.current != nil
        guard let host = anchor.host, let window = anchor.overlay else { return }
        host.rootView = AnyView(NotificationOverlay(manager: manager).environment(\.locale, locale))
        if visible {
            window.isHidden = false
        } else {
            // Let the exit transition finish before the window stops drawing.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                if manager.current == nil { window.isHidden = true }
            }
        }
    }
}
