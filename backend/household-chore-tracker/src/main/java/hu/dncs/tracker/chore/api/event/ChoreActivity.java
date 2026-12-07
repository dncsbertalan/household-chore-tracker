package hu.dncs.tracker.chore.api.event;

import java.util.List;
import java.util.UUID;

/** A chore change aimed at specific people rather than the whole household. */
public record ChoreActivity(Kind kind, UUID householdId, UUID choreId, UUID completionId, String choreTitle,
                            UUID actorUserId, List<UUID> recipients) {
    public enum Kind { ASSIGNED, COMPLETION_APPROVED, COMPLETION_REJECTED }

    public ChoreActivity {
        recipients = recipients.stream().filter(id -> !id.equals(actorUserId)).distinct().toList();
    }
}
