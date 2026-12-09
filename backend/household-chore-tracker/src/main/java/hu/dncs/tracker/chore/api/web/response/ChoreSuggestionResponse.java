package hu.dncs.tracker.chore.api.web.response;

import hu.dncs.tracker.chore.application.model.ChoreSuggestion;
import hu.dncs.tracker.chore.domain.model.ChoreCreationPattern;
import hu.dncs.tracker.chore.domain.model.ChoreRecurrenceUnit;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

/** A drafted chore for the user to review. Nothing is saved until they create it. */
public record ChoreSuggestionResponse(String title, String description, ChoreCreationPattern pattern,
        ChoreRecurrenceUnit recurrenceUnit, int recurrenceInterval, Instant scheduledAt, Instant dueAt,
        List<UUID> assignedMemberIds, int requiredApprovalCount, String explanation) {

    public static ChoreSuggestionResponse from(ChoreSuggestion suggestion) {
        return new ChoreSuggestionResponse(suggestion.title(), suggestion.description(), suggestion.pattern(),
                suggestion.recurrenceUnit(), suggestion.recurrenceInterval(), suggestion.scheduledAt(), suggestion.dueAt(),
                suggestion.assignedMemberIds(), suggestion.requiredApprovalCount(), suggestion.explanation());
    }
}
