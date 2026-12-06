package hu.dncs.tracker.chore.infrastructure.persistence;

import hu.dncs.tracker.chore.domain.model.ChoreCompletion;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.*;
import hu.dncs.tracker.chore.application.model.ChoreHistoryEntry;

public interface ChoreCompletionRepository extends JpaRepository<ChoreCompletion, UUID> {
    @org.springframework.data.jpa.repository.Query("""
        select completion from ChoreCompletion completion, ChoreOccurrence occurrence, Chore chore
        where completion.choreOccurrenceId = occurrence.choreOccurrenceId and occurrence.choreId = chore.choreId
          and chore.householdId = :householdId and completion.status = hu.dncs.tracker.chore.domain.model.ChoreCompletionStatus.APPROVED
        order by completion.submittedAt desc
        """)
    List<ChoreCompletion> recentApproved(UUID householdId, org.springframework.data.domain.Pageable page);

    List<ChoreCompletion> findAllByChoreOccurrenceIdInOrderBySubmittedAtDescChoreCompletionIdDesc(Collection<UUID> ids);

    @org.springframework.data.jpa.repository.Query("""
        select new hu.dncs.tracker.chore.application.model.ChoreHistoryEntry(c.choreId, s.choreCompletionId,
                c.householdId, s.completedByHouseholdMemberId, o.title, s.submittedAt,
                coalesce(member.nickname, concat(profile.firstName, ' ', profile.lastName)))
        from ChoreCompletion s, ChoreOccurrence o, Chore c, HouseholdMember member, User profile
        where member.householdMemberId = s.completedByHouseholdMemberId and profile.id = member.userId
            and s.choreOccurrenceId = o.choreOccurrenceId and o.choreId = c.choreId
            and s.status = hu.dncs.tracker.chore.domain.model.ChoreCompletionStatus.APPROVED
            and exists (select m.householdMemberId from HouseholdMember m where m.userId = :userId
                and m.removedAt is null and m.household.householdId = c.householdId)
        order by s.submittedAt desc, s.choreCompletionId desc
        """)
    List<ChoreHistoryEntry> history(UUID userId, org.springframework.data.domain.Pageable page);
}
