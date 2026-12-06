package hu.dncs.tracker.chore.application.model;

import java.time.Instant;
import java.util.UUID;

public record ChoreHistoryEntry(UUID choreId, UUID completionId, UUID householdId, UUID memberId,
                                String title, Instant submittedAt, String memberName, Instant dueAt) {}
