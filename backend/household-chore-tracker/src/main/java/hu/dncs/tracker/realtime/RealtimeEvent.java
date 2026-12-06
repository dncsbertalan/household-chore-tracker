package hu.dncs.tracker.realtime;

import java.time.Instant;
import java.util.UUID;

public record RealtimeEvent<T>(UUID eventId, Type type, Instant timestamp, T payload) {
    public enum Type { HOUSEHOLD_INVITATION_RECEIVED }
}
