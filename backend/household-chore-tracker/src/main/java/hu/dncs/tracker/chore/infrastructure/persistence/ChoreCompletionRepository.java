package hu.dncs.tracker.chore.infrastructure.persistence;

import hu.dncs.tracker.chore.domain.model.ChoreCompletion;
import hu.dncs.tracker.chore.domain.model.ChoreCompletionStatus;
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
                coalesce(member.nickname, concat(profile.firstName, ' ', profile.lastName)), o.dueAt)
        from ChoreCompletion s, ChoreOccurrence o, Chore c, HouseholdMember member, User profile
        where (:choreId is null or c.choreId = :choreId) and (:householdId is null or c.householdId = :householdId)
            and member.householdMemberId = s.completedByHouseholdMemberId and profile.id = member.userId
            and s.choreOccurrenceId = o.choreOccurrenceId and o.choreId = c.choreId
            and s.status = hu.dncs.tracker.chore.domain.model.ChoreCompletionStatus.APPROVED
            and exists (select m.householdMemberId from HouseholdMember m where m.userId = :userId
                and m.removedAt is null and m.household.householdId = c.householdId)
        order by s.submittedAt desc, s.choreCompletionId desc
        """)
    List<ChoreHistoryEntry> history(UUID userId, UUID choreId, UUID householdId, org.springframework.data.domain.Pageable page);

    @org.springframework.data.jpa.repository.Query("""
        select count(s) from ChoreCompletion s, ChoreOccurrence o
        where s.choreOccurrenceId = o.choreOccurrenceId and o.choreId = :choreId
        and s.status = hu.dncs.tracker.chore.domain.model.ChoreCompletionStatus.APPROVED
        """)
    long countFinalized(UUID choreId);

    Optional<ChoreCompletion> findFirstByChoreOccurrenceIdAndStatusOrderBySubmittedAtDescChoreCompletionIdDesc(
            UUID occurrenceId, ChoreCompletionStatus status);

    interface ActivityBucket {
        int getWeekIndex();
        UUID getChoreId();
        String getTitle();
        long getOnTime();
        long getLate();
        long getUndated();
    }

    @org.springframework.data.jpa.repository.Query(value = """
        select ((cast(timezone(:zone, s.submitted_at) as date) - cast(:firstWeek as date)) / 7) as "weekIndex",
               c.chore_id as "choreId", c.title as title,
               count(*) filter (where s.submitted_at <= (o.due_at at time zone 'UTC')) as "onTime",
               count(*) filter (where s.submitted_at > (o.due_at at time zone 'UTC')) as late,
               count(*) filter (where o.due_at is null) as undated
        from chore_completion s
        join chore_occurrence o on o.chore_occurrence_id = s.chore_occurrence_id
        join chore c on c.chore_id = o.chore_id
        where c.household_id = :householdId and s.status = 'APPROVED'
          and s.submitted_at >= :since and s.submitted_at <= :until
        group by 1, c.chore_id, c.title
        order by 1, c.title, c.chore_id
        """, nativeQuery = true)
    List<ActivityBucket> activityBuckets(UUID householdId, String zone, java.time.LocalDate firstWeek,
                                          java.time.Instant since, java.time.Instant until);
}
