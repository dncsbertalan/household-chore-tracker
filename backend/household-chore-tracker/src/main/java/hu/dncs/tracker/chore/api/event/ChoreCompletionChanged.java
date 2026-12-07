package hu.dncs.tracker.chore.api.event;

import java.util.List;
import java.util.UUID;

public record ChoreCompletionChanged(UUID householdId, UUID choreId, UUID completionId, String choreTitle,
                                     boolean needsApproval, UUID completedByUserId, List<UUID> recipients) {}
