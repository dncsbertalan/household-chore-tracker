package hu.dncs.tracker.chore.application.usecase;

import hu.dncs.tracker.chore.application.model.CreatedChore;
import hu.dncs.tracker.chore.domain.model.*;
import hu.dncs.tracker.chore.infrastructure.persistence.*;
import hu.dncs.tracker.household.infrastructure.persistence.HouseholdMemberRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import hu.dncs.tracker.chore.application.ChoreActionPolicy;
import hu.dncs.tracker.chore.application.model.ChoreDetails;
import java.util.*;
import hu.dncs.tracker.chore.application.model.ChoreHistoryEntry;
import java.util.function.Function;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
@Transactional(readOnly = true)
public class GetChoresUseCase {
    private final ChoreRepository chores;
    private final ChoreScheduleRepository schedules;
    private final ChoreOccurrenceRepository occurrences;
    private final HouseholdMemberRepository members;

    public List<CreatedChore> execute(UUID userId, UUID householdId) {
        return execute(userId, householdId, false);
    }

    public List<CreatedChore> execute(UUID userId, UUID householdId, boolean assignedToMe) {
        if (householdId != null && members.findByHousehold_HouseholdIdAndUserId(householdId, userId).isEmpty()) {
            throw new AccessDeniedException("Household membership is required.");
        }
        var visible = chores.findVisible(userId, householdId);
        if (assignedToMe) {
            var memberIds = members.findAllByUserIdOrderByHousehold_NameAsc(userId).stream()
                    .map(member -> member.getHouseholdMemberId()).collect(Collectors.toSet());
            visible = visible.stream().filter(chore -> chore.getAssignedMemberIds().stream().anyMatch(memberIds::contains)).toList();
        }
        if (visible.isEmpty()) return List.of();
        var ids = visible.stream().map(Chore::getChoreId).toList();
        var byChore = schedules.findAllByChoreIdIn(ids).stream().collect(Collectors.toMap(ChoreSchedule::getChoreId, Function.identity()));
        var latest = occurrences.findLatest(ids).stream()
                .collect(Collectors.toMap(ChoreOccurrence::getChoreId, Function.identity()));
        return visible.stream().map(c -> new CreatedChore(c, byChore.get(c.getChoreId()), latest.get(c.getChoreId()))).toList();
    }

    private final ChoreCompletionRepository completions;
    private final ChoreApprovalRepository approvals;
    private final ChoreActionPolicy policy;

    public List<ChoreDetails> overview(UUID userId) {
        var visible = execute(userId, null);
        if (visible.isEmpty()) return List.of();
        var actors = members.findAllByUserIdOrderByHousehold_NameAsc(userId).stream()
                .collect(Collectors.toMap(m -> m.getHousehold().getHouseholdId(), Function.identity()));
        var ids = visible.stream().map(CreatedChore::occurrence).filter(Objects::nonNull)
                .map(ChoreOccurrence::getChoreOccurrenceId).toList();
        var submissions = completions.findAllByChoreOccurrenceIdInOrderBySubmittedAtDescChoreCompletionIdDesc(ids)
                .stream().collect(Collectors.toMap(ChoreCompletion::getChoreOccurrenceId, Function.identity(), (first, rest) -> first));
        var reviews = approvals.findAllByChoreCompletionIdInOrderByReviewedAtAscChoreApprovalIdAsc(
                submissions.values().stream().map(ChoreCompletion::getChoreCompletionId).toList()).stream()
                .collect(Collectors.groupingBy(ChoreApproval::getChoreCompletionId));
        return visible.stream().map(item -> {
            var current = item.occurrence();
            var history = current == null ? List.<ChoreOccurrence>of() : List.of(current);
            var submission = current == null ? null : submissions.get(current.getChoreOccurrenceId());
            var votes = submission == null ? List.<ChoreApproval>of() : reviews.getOrDefault(submission.getChoreCompletionId(), List.of());
            var actions = policy.actions(item.chore(), item.schedule(), current, submission, votes,
                    actors.get(item.chore().getHouseholdId()), history);
            return new ChoreDetails(item, history, submission == null ? List.of() : List.of(submission), votes, actions);
        }).toList();
    }


    /** Approved completions visible to the user, newest first, optionally narrowed to one chore or one household. */
    public List<ChoreHistoryEntry> history(UUID userId, UUID choreId, UUID householdId, int page) {
        return completions.history(userId, choreId, householdId, org.springframework.data.domain.PageRequest.of(page, 50));
    }

    private final java.time.Clock clock;

    public record Statistics(java.time.LocalDate firstWeek, List<ChoreCompletionRepository.ActivityBucket> buckets) {}

    public Statistics statistics(UUID userId, UUID householdId, String timeZone) {
        if (members.findByHousehold_HouseholdIdAndUserId(householdId, userId).isEmpty()) {
            throw new AccessDeniedException("Household membership is required.");
        }
        java.time.ZoneId zone;
        try {
            zone = java.time.ZoneId.of(timeZone);
        } catch (java.time.DateTimeException invalid) {
            throw new hu.dncs.tracker.chore.application.exception.InvalidChoreException("Unknown time zone.");
        }
        var until = clock.instant();
        var firstWeek = until.atZone(zone).toLocalDate()
                .with(java.time.temporal.TemporalAdjusters.previousOrSame(java.time.DayOfWeek.MONDAY)).minusWeeks(7);
        return new Statistics(firstWeek, completions.activityBuckets(householdId, zone.getId(), firstWeek,
                firstWeek.atStartOfDay(zone).toInstant(), until));
    }
}
