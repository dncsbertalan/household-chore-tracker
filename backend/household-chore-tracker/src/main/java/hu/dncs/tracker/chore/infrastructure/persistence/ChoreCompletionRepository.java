package hu.dncs.tracker.chore.infrastructure.persistence;

import hu.dncs.tracker.chore.domain.model.ChoreCompletion;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.*;

public interface ChoreCompletionRepository extends JpaRepository<ChoreCompletion, UUID> {
    @org.springframework.data.jpa.repository.Query("""
        select completion from ChoreCompletion completion, ChoreOccurrence occurrence, Chore chore
        where completion.choreOccurrenceId = occurrence.choreOccurrenceId and occurrence.choreId = chore.choreId
          and chore.householdId = :householdId and completion.status = hu.dncs.tracker.chore.domain.model.ChoreCompletionStatus.APPROVED
        order by completion.submittedAt desc
        """)
    List<ChoreCompletion> recentApproved(UUID householdId, org.springframework.data.domain.Pageable page);

    List<ChoreCompletion> findAllByChoreOccurrenceIdInOrderBySubmittedAtDescChoreCompletionIdDesc(Collection<UUID> ids);
}
