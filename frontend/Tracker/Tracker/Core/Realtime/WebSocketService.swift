import Foundation

@MainActor
final class WebSocketService {
    private let baseURL: URL
    private let session: URLSession
    private let tokenRefresher: TokenRefresher
    private var loop: Task<Void, Never>?
    private var socket: URLSessionWebSocketTask?

    init(baseURL: URL, session: URLSession, tokenRefresher: TokenRefresher) {
        self.baseURL = baseURL
        self.session = session
        self.tokenRefresher = tokenRefresher
    }

    private func eventSocket(rejected: String?) async throws -> (URLSessionWebSocketTask, String) {
        guard let token = try await tokenRefresher.accessToken(rejected: rejected) else {
            throw APIError.unauthorized
        }
        var components = URLComponents(url: baseURL.appendingPathComponent("api/v1/events"),
                                       resolvingAgainstBaseURL: false)
        components?.scheme = baseURL.scheme == "https" ? "wss" : "ws"
        guard let url = components?.url else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        return (session.webSocketTask(with: request), token)
    }

    func stop() {
        loop?.cancel()
        loop = nil
        socket?.cancel(with: .goingAway, reason: nil)
        socket = nil
    }

    func start(onConnected: @escaping () -> Void, onEvent: @escaping (ServerEventDto) -> Void) {
        guard loop == nil else { return }
        loop = Task {
            var delay = 1.0
            var rejected: String?
            while !Task.isCancelled {
                do {
                    let (task, token) = try await eventSocket(rejected: rejected)
                    try Task.checkCancellation()
                    rejected = nil
                    socket = task
                    task.resume()
                    do {
                        try await withCheckedThrowingContinuation { (reply: CheckedContinuation<Void, Error>) in
                            task.sendPing { error in
                                if let error { reply.resume(throwing: error) }
                                else { reply.resume() }
                            }
                        }
                        try Task.checkCancellation()
                        onConnected()
                        while !Task.isCancelled {
                            let frame = try await task.receive()
                            try Task.checkCancellation()
                            delay = 1
                            let data: Data
                            switch frame {
                            case .string(let text): data = Data(text.utf8)
                            case .data(let bytes): data = bytes
                            @unknown default: continue
                            }
                            if let event = try? JSONDecoder().decode(ServerEventDto.self, from: data) {
                                onEvent(event)
                            }
                        }
                    } catch {
                        if (task.response as? HTTPURLResponse)?.statusCode == 401 || task.closeCode == .policyViolation {
                            rejected = token
                        }
                    }
                    task.cancel(with: .goingAway, reason: nil)
                    guard !Task.isCancelled else { return }
                    socket = nil
                } catch {
                    guard !Task.isCancelled else { return }
                }
                do {
                    try await Task.sleep(for: .seconds(Double.random(in: delay/2...delay)))
                } catch { return }
                delay = min(delay * 2, 60)
            }
        }
    }
}
