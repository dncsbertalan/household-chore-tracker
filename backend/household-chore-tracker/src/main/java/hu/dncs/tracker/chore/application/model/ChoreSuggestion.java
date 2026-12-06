package hu.dncs.tracker.chore.application.model;

import hu.dncs.tracker.chore.domain.model.*;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

public record ChoreSuggestion(String title, String description, ChoreCreationPattern pattern,
        ChoreRecurrenceUnit recurrenceUnit, int recurrenceInterval, Instant scheduledAt, Instant dueAt,
        List<UUID> assignedMemberIds, int requiredApprovalCount, String explanation) {}
