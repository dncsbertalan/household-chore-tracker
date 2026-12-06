package hu.dncs.tracker.chore.api.event;

import java.util.UUID;

public record ChoreChanged(UUID householdId, UUID choreId, UUID actorUserId) {}
