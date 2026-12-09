package hu.dncs.tracker.chore.api.web.response;

import hu.dncs.tracker.chore.application.model.ChoreHistoryEntry;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

/** One approved completion in a chore's or the user's completion history. */
public record ChoreHistoryEntryResponse(UUID choreId, UUID completionId, UUID householdId, UUID memberId,
                                        String title, Instant submittedAt, String memberName, Instant dueAt) {

    public static ChoreHistoryEntryResponse from(ChoreHistoryEntry entry) {
        return new ChoreHistoryEntryResponse(entry.choreId(), entry.completionId(), entry.householdId(), entry.memberId(),
                entry.title(), entry.submittedAt(), entry.memberName(), entry.dueAt());
    }

    public static List<ChoreHistoryEntryResponse> from(List<ChoreHistoryEntry> entries) {
        return entries.stream().map(ChoreHistoryEntryResponse::from).toList();
    }
}
