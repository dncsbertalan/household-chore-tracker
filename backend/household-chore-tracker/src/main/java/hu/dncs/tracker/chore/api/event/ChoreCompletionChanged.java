package hu.dncs.tracker.chore.api.event;

import java.util.List;
import java.util.UUID;

public record ChoreCompletionChanged(UUID choreId, UUID completionId, String choreTitle,
                                     boolean needsApproval, List<UUID> recipients) {}
