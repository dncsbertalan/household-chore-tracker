import SwiftUI

@MainActor
@Observable
final class InAppNotifications {
    struct Banner: Identifiable {
        var id = UUID()
        let title: LocalizedStringKey
        let message: LocalizedStringKey
        var symbol = "bell.fill"
        var action: (() -> Void)?
    }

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
        timer?.cancel()
        current = queue.isEmpty ? nil : queue.removeFirst()
        guard current != nil else { return }
        timer = Task {
            do { try await Task.sleep(for: .seconds(5)) } catch { return }
            advance()
        }
    }

    func clear() {
        seen.removeAll()
        queue.removeAll()
        advance()
    }
}
