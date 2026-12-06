package hu.dncs.tracker.realtime;

import jakarta.annotation.PreDestroy;
import lombok.RequiredArgsConstructor;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.stereotype.Component;
import org.springframework.web.socket.*;
import org.springframework.web.socket.handler.ConcurrentWebSocketSessionDecorator;
import org.springframework.web.socket.handler.TextWebSocketHandler;
import tools.jackson.databind.ObjectMapper;

import java.io.IOException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.*;
import java.util.concurrent.*;

@Component
@RequiredArgsConstructor
public class UserEventPublisher extends TextWebSocketHandler {
    private final ObjectMapper mapper;
    private final Clock clock;
    private final Map<UUID, Map<String, Connection>> users = new HashMap<>();
    private final ScheduledThreadPoolExecutor expiry = new ScheduledThreadPoolExecutor(1);
    private final ExecutorService delivery = Executors.newVirtualThreadPerTaskExecutor();

    private record Connection(WebSocketSession socket, Instant expiresAt, ScheduledFuture<?> timeout) {}

    @Override
    public synchronized void afterConnectionEstablished(WebSocketSession socket) throws IOException {
        if (!(socket.getPrincipal() instanceof JwtAuthenticationToken auth) || !auth.isAuthenticated()) {
            socket.close(CloseStatus.POLICY_VIOLATION);
            return;
        }
        var user = UUID.fromString(auth.getToken().getSubject());
        var expiresAt = auth.getToken().getExpiresAt();
        if (expiresAt == null || !expiresAt.isAfter(clock.instant())) {
            socket.close(CloseStatus.POLICY_VIOLATION);
            return;
        }
        var guarded = new ConcurrentWebSocketSessionDecorator(socket, 5000, 65536);
        expiry.setRemoveOnCancelPolicy(true);
        var timeout = expiry.schedule(() -> disconnect(socket, CloseStatus.POLICY_VIOLATION),
                Duration.between(clock.instant(), expiresAt).toMillis(), TimeUnit.MILLISECONDS);
        users.computeIfAbsent(user, ignored -> new HashMap<>()).put(socket.getId(),
                new Connection(guarded, expiresAt, timeout));
    }

    @Override
    public synchronized void afterConnectionClosed(WebSocketSession socket, CloseStatus status) {
        if (!(socket.getPrincipal() instanceof JwtAuthenticationToken auth)) return;
        var user = UUID.fromString(auth.getToken().getSubject());
        var sessions = users.get(user);
        if (sessions == null) return;
        var removed = sessions.remove(socket.getId());
        if (removed != null) removed.timeout().cancel(false);
        if (sessions.isEmpty()) users.remove(user);
    }

    @Override
    public void handleTransportError(WebSocketSession socket, Throwable error) {
        disconnect(socket, CloseStatus.SERVER_ERROR);
    }

    private void disconnect(WebSocketSession socket, CloseStatus status) {
        afterConnectionClosed(socket, status);
        try {
            socket.close(status);
        } catch (IOException | RuntimeException ignored) {
            // Already removed from delivery.
        }
    }

    public void send(UUID recipient, RealtimeEvent<?> event) {
        List<Connection> targets;
        synchronized (this) {
            targets = List.copyOf(users.getOrDefault(recipient, Map.of()).values());
        }
        if (targets.isEmpty()) return;
        var message = new TextMessage(mapper.writeValueAsString(event));
        for (var target : targets) {
            delivery.execute(() -> {
                if (!target.expiresAt().isAfter(clock.instant())) return;
                try {
                    target.socket().sendMessage(message);
                } catch (IOException | RuntimeException failure) {
                    disconnect(target.socket(), CloseStatus.SERVER_ERROR);
                }
            });
        }
    }

    @PreDestroy
    void shutdown() {
        expiry.shutdownNow();
        delivery.shutdownNow();
    }
}
