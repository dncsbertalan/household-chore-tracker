import SwiftUI

@MainActor
@Observable
final class InAppNotifications {
    struct Banner: Identifiable {
        var id = UUID()
        let title: LocalizedStringKey
        let message: LocalizedStringKey
        var symbol = "bell.fill"
        var tint = Theme.Colors.accent
        /// Runs when the banner body is tapped, usually to open the related screen.
        var open: (() -> Void)?
        var actions: [Action] = []
    }

    /// A button on the banner. With a `success` text it does the work in place and confirms it;
    /// without one it is a shortcut (such as opening a screen) and the banner leaves right away.
    struct Action: Identifiable {
        var id = UUID()
        let title: LocalizedStringKey
        var symbol: String?
        var isPrimary = false
        var success: LocalizedStringKey?
        let perform: @MainActor () async throws -> Void
    }

    /// Thrown by an action whose subject was already handled elsewhere.
    struct Unavailable: Error {}

    static let plainDuration: Duration = .seconds(5)
    static let actionableDuration: Duration = .seconds(10)

    private(set) var current: Banner?
    private var seen = Set<UUID>()
    private var queue: [Banner] = []
    private var timer: Task<Void, Never>?

    func enqueue(_ banner: Banner) {
        guard seen.insert(banner.id).inserted else { return }
        queue.append(banner)
        if current == nil { advance() }
    }

    func advance() {
        current = queue.isEmpty ? nil : queue.removeFirst()
        guard let current else {
            timer?.cancel()
            return
        }
        dismiss(after: current.actions.isEmpty ? Self.plainDuration : Self.actionableDuration)
    }

    /// Keeps the current banner on screen until `dismiss(after:)` or `advance()` is called.
    func hold() { timer?.cancel() }

    func dismiss(after delay: Duration) {
        timer?.cancel()
        let id = current?.id
        timer = Task {
            do { try await Task.sleep(for: delay) } catch { return }
            if current?.id == id { advance() }
        }
    }

    func clear() {
        seen.removeAll()
        queue.removeAll()
        advance()
    }
}
